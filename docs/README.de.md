<p align="center">
  <img src="logo.svg" alt="OptimCE-Logo" width="160">
</p>

# OptimCE

[![Website](https://img.shields.io/badge/Website-optimce.be-2e7d32.svg)](https://www.optimce.be/de/)
[![Lizenz](https://img.shields.io/badge/Lizenz-Apache%202.0-blue.svg)](../LICENSE)
[![Übersetzungsstatus](https://hosted.weblate.org/widgets/optimce/-/svg-badge.svg)](https://hosted.weblate.org/engage/optimce/)
[![en](https://img.shields.io/badge/lang-en-lightgrey.svg)](../README.md)
[![fr](https://img.shields.io/badge/lang-fr-lightgrey.svg)](README.fr.md)
[![de](https://img.shields.io/badge/lang-de-43a047.svg)](README.de.md)
[![nl](https://img.shields.io/badge/lang-nl-lightgrey.svg)](README.nl.md)

OptimCE ist eine Open-Source-Plattform für die Verwaltung von
Erneuerbare-Energie-Gemeinschaften, entwickelt für den belgischen
Energy-Sharing-Kontext. Sie vereint ein Mitglieder-CRM, Verteilungsschlüssel
und Simulationen für das Energieteilen, Rechnungsstellung,
Dokumentenerzeugung und ein Community-Nachrichtenboard hinter einer einzigen
authentifizierten Webanwendung. Mehr über das Projekt erfahren Sie auf
[www.optimce.be](https://www.optimce.be/de/).

Dieses Repository ist das **Entwicklungs-Monorepo**: Es bündelt alle
OptimCE-Dienste als Git-Submodule und stellt die Docker-Compose-Umgebung
bereit, um die gesamte Plattform lokal auszuführen. Ein Beispiel für ein
Produktions-Deployment finden Sie unter
[OptimCE/production](https://github.com/OptimCE/production).

## Repository-Struktur

Der Code der Dienste liegt in den einzelnen Repositories, die hier als
Submodule eingebunden sind:

| Pfad | Repository | Beschreibung |
|---|---|---|
| `crm-backend/` | [OptimCE/crm-backend](https://github.com/OptimCE/crm-backend) | CRM-Backend-API (Node.js / TypeScript) |
| `crm-frontend/` | [OptimCE/crm-frontend](https://github.com/OptimCE/crm-frontend) | Weboberfläche (Angular) |
| `allocation-key-generation/` | [OptimCE/allocation-key-generation](https://github.com/OptimCE/allocation-key-generation) | Dienst zur Erzeugung der Verteilungsschlüssel für das Energieteilen (Python) |
| `simulation-key/` | [OptimCE/allocation-key-simulation](https://github.com/OptimCE/allocation-key-simulation) | Simulationsdienst für Verteilungsschlüssel (Python) |
| `administrative-document/` | [OptimCE/administrative-document](https://github.com/OptimCE/administrative-document) | Dienst für regulatorische Dossiers und die Erzeugung der CWaPE-Formulare (Python) |
| `billing/` | [OptimCE/billing](https://github.com/OptimCE/billing) | Rechnungsdienst (Python) |
| `document-generation/` | [OptimCE/document-generation](https://github.com/OptimCE/document-generation) | Dienst zur Dokumentenerzeugung (Python) |
| `news-board/` | [OptimCE/news-board](https://github.com/OptimCE/news-board) | Community-Nachrichtenboard (Python) |
| `notification-dispatch/` | [OptimCE/notification-dispatch](https://github.com/OptimCE/notification-dispatch) | Worker für den Versand ausgehender E-Mails (Python) |
| `live-data/` | [OptimCE/live-data](https://github.com/OptimCE/live-data) | Telemetriedienst für intelligente Zähler über MQTT (Python) |
| `signature/` | [OptimCE/signature](https://github.com/OptimCE/signature) | Dienst für elektronische Signaturen (Python) |
| `dso-lookup/` | [OptimCE/dso-lookup](https://github.com/OptimCE/dso-lookup) | Suche des Verteilernetzbetreibers einer belgischen Adresse (Python, intern) |
| `keycloak/kc-groupid-mapper/` | [OptimCE/kc-groupid-mapper](https://github.com/OptimCE/kc-groupid-mapper) | Keycloak-Mapper, der Gruppeninformationen zu Tokens hinzufügt |
| `keycloak/optimce-keycloak-theme/` | [OptimCE/optimce-keycloak-theme](https://github.com/OptimCE/optimce-keycloak-theme) | Keycloak-Login-Theme (Keycloakify) |
| `krakend/swagger2krakend/` | [OptimCE/swagger2krakend](https://github.com/OptimCE/swagger2krakend) | OpenAPI → KrakenD-Konfigurationsgenerator (Python) |

Die übrigen Verzeichnisse enthalten die Orchestrierungs- und
Infrastrukturkonfiguration dieses Repositories:

| Pfad | Beschreibung |
|---|---|
| `krakend/` | Konfiguration des API-Gateways (generierte `krakend.json` und OpenAPI-Quellen) |
| `keycloak/` | Keycloak-Image, Realm-Konfiguration und Provider |
| `nginx/` | Reverse-Proxy-Konfiguration und Zertifikate |
| `contracts/` | Der Vertrag des Datenexports: Schemas der Nachrichten und Dateien, Beispiele und das Python-Kit, von dem jeder Dienst eine Kopie enthält |
| `postgres/` | Provisionierung und Prüfung der vereinheitlichten Datenbankinstanz — Rollen, Datenbanken, Rechte ([README](../postgres/README.md)) |
| `mosquitto/` | Konfiguration des MQTT-Brokers für Live Data (`mosquitto.conf`) |
| `minio/` | Der Speicher des Datenexports: Lebenszyklus des Buckets und Rechte der Konten |
| `nats/` | Konfiguration des NATS-Servers |
| `crm-frontend-config/` | Generierte Laufzeitkonfiguration des Frontends |
| `reference/` | Gemeinsame Referenzdaten (`regulators.json`, `key-rules.json`) |
| `scripts/` | End-to-End-Prüfungen gegen den laufenden Entwicklungs-Stack, z. B. `verify-live-ingest.sh` für Live Data und `verify-export-contract.sh` für den Datenexport, sowie `check-export-parity.sh`, das die Kopien des Export-Kits vergleicht |

## Architektur

Der Entwicklungs-Stack (`docker-compose.dev.yml`) führt folgende Dienste aus:

**Anwendungen**
- **crm-frontend**: Angular-Benutzeroberfläche
- **crm-backend**: CRM-Backend-API
- **crm-outbox-relay**: veröffentlicht die Outbox-Ereignisse des CRM auf NATS
- **crm-export-worker**: stellt die Datenexporte (DSGVO) zu ZIP-Archiven zusammen
- **allocation-key-generation** (+ Worker): Berechnung der Verteilungsschlüssel
- **simulation-key** (+ Worker): Energy-Sharing-Simulationen
- **administrative-document** (+ Worker): regulatorische Dossiers, CWaPE-Fristen
  und Formularerzeugung
- **billing** (+ Worker): Rechnungsstellung
- **live-data** (+ Worker, + Scheduler): Telemetrie intelligenter Zähler über
  MQTT — Geräteregistrierung, Erfassung, stündliche und tägliche Aggregate
- **signature** (+ Worker, + test-pki): elektronische Signaturen, mit einer
  Wegwerf-Zertifizierungsstelle und einem Zeitstempeldienst für die Entwicklung
- **dso-lookup**: Verteilernetzbetreiber einer belgischen Adresse, nur von
  crm-backend aufgerufen
- **document-generation**: Worker für die Dokumentenerzeugung
- **notification-dispatch**: Worker für den Versand ausgehender E-Mails
- **optimce-news-board**: Community-Nachrichtenboard

**Datenbanken** (PostgreSQL)
- **postgres**: eine Instanz, acht logische Datenbanken — `crm_db`,
  `allocation_key_local`, `simulation_key_local`, `news_board_local`,
  `billing_local`, `administrative_document_local`, `live_data_local`,
  `signature_local` — jede im Besitz einer eigenen Login-Rolle. Siehe
  [postgres/README.md](../postgres/README.md).
- **keycloak-db**: eine eigene Instanz; Keycloak verwaltet sein eigenes Schema.

**Plattform**
- **keycloak**: Authentifizierungsserver
- **krakend**: API-Gateway
- **reverse-proxy**: Nginx-Reverse-Proxy, zentraler Einstiegspunkt der Anwendung
- **minio**: S3-kompatibler Objektspeicher
- **nats**: Messaging zwischen den Diensten und ihren Workern
- **mosquitto** (+ mosquitto-init, mosquitto-roles): MQTT-Broker für die
  Live-Data-Telemetrie, mit dem Dynamic-Security-Plugin; die beiden einmalig
  laufenden Container legen vor seinem Start die Sicherheitsdatei und danach
  seine Rollen an
- **redis**: Echtzeitereignisse zwischen den Diensten und der Anwendung
- **best-address**: Suche belgischer Adressen (BeST)
- **mailpit**, **greenmail**: E-Mail in der Entwicklung — Catcher für ausgehende
  E-Mails und Testpostfach (IMAP + SMTP)
- **jaeger**: verteiltes Tracing (OpenTelemetry)

**Konfigurationsgenerierung** (Profil `init`, einmalig laufende Container)
- **swagger-doc-gen**, **generation-doc-gen**, **simulation-doc-gen**,
  **news-doc-gen**, **billing-doc-gen**, **administrative-document-doc-gen**,
  **live-data-doc-gen**, **signature-doc-gen**: sammeln die OpenAPI-Spezifikation
  der einzelnen Dienste
- **krakend-config**, **keycloak-config**, **nginx-config**,
  **crm-frontend-config**: erzeugen die Konfiguration von Gateway,
  Authentifizierung, Proxy und Frontend aus Vorlagen

## Erste Schritte

### Voraussetzungen

- Docker
- Docker Compose
- Git

### Klonen

Die Dienste sind Git-Submodule, klonen Sie daher rekursiv:

```bash
git clone --recurse-submodules https://github.com/OptimCE/monorepo.git
cd monorepo
```

Falls Sie bereits ohne Submodule geklont haben:

```bash
git submodule update --init --recursive
```

### Umgebungsvariablen

Bevor Sie die Anwendung starten, konfigurieren Sie die Datei `.env.dev` mit den
passenden Umgebungsvariablen, insbesondere den Passwörtern:

```bash
# Passwörter in .env.dev anpassen
CRM_DB_PASSWORD=changeme_db_password
KEYCLOAK_DB_PASSWORD=changeme_keycloak_db_password
KEYCLOAK_BOOTSTRAP_ADMIN_PASSWORD=admin
```

`.env.dev` ist versioniert: Tragen Sie dort nie ein echtes Geheimnis ein. Werte,
die nur Ihnen gehören (die Zugangsdaten für die Social-Anmeldung unten), gehören
in `.env.dev.local`, das git ignoriert.

### Social-Anmeldung (optional)

Die Anmeldeseite kann neben dem Formular mit E-Mail und Passwort **Google**,
**Microsoft** und **Facebook** anbieten. Jeder Anbieter bleibt aus, bis Sie ihm
Zugangsdaten geben, und die Seite zeigt nur die konfigurierten Anbieter.

1. Legen Sie beim Anbieter eine OAuth-Anwendung an und registrieren Sie diese
   Weiterleitungs-URI:

   ```text
   http://localhost:8087/keycloak/realms/optimce-realm/broker/<alias>/endpoint
   ```

   mit `<alias>` = `google`, `microsoft` oder `facebook`.
   - Google akzeptiert `http://localhost` als Weiterleitungs-URI.
   - Microsoft: Der Standard-Tenant `common` (private und Arbeitskonten)
     verlangt eine App für beliebige Verzeichnisse und private Konten; eine
     Single-Tenant-App braucht `AUTH_IDP_MICROSOFT_TENANT_ID`.
   - Facebook akzeptiert `http://localhost` nur, solange die App im
     Entwicklungsmodus ist.
2. Kopieren Sie die Vorlage und tragen Sie Client-ID und Geheimnis jedes
   gewünschten Anbieters ein:

   ```bash
   cp .env.dev.local.example .env.dev.local
   ```

3. Wenden Sie sie auf den laufenden Realm an (ohne Neustart):

   ```bash
   ./docker-stack.sh sync-realm
   ```

Beide Werte eines Anbieters leeren und `sync-realm` erneut ausführen schaltet ihn
ab: Der Anbieter wird deaktiviert, nicht gelöscht, und bereits verknüpfte Konten
bleiben erhalten. Wird nur einer der beiden Werte gesetzt, schlägt die
Synchronisierung fehl und nennt die fehlende Variable.

Eine Social-Anmeldung, deren E-Mail zu einem bestehenden Konto passt, wird nicht
stillschweigend zusammengeführt: Keycloak bittet den Benutzer um Bestätigung und
schickt dann einen Link an diese Adresse (ohne SMTP-Server fragt es nach dem
Passwort dieses Kontos). Google-Adressen gelten als verifiziert, die von
Microsoft und Facebook nicht.

Das Unterzeichnen eines Dokuments und der Datenexport verlangen eine frische
Anmeldung. Bei einem Social-Konto läuft diese Anmeldung erneut über den
Anbieter:

- Microsoft fragt beim Unterzeichnen erneut nach seinem Passwort (Keycloak
  gibt `prompt=login` weiter); beim Export genügt ein Klick, solange der
  Benutzer dort noch angemeldet ist.
- Google zeigt seine Kontoauswahl: ein Klick, solange der Benutzer dort noch
  angemeldet ist. Google lehnt `prompt=login` ab und ignoriert `max_age`: Die
  Synchronisierung setzt `select_account` auf den Google-Anbieter, und jede
  Google-Anmeldung zeigt diese Auswahl.
- Facebook unterstützt keines von beiden: Solange der Benutzer dort noch
  angemeldet ist, genügt ein Klick.

### Datenbank-Initialisierung

Alle Anwendungsdatenbanken liegen in **einer** PostgreSQL-Instanz (der Dienst
`postgres`, Host-Port 8080) — eine logische Datenbank pro Dienst, jede im Besitz
einer eigenen Login-Rolle. Der Sidecar `postgres-init` provisioniert Rollen,
Datenbanken, Schemata, Seed-Daten und Rechte bei **jedem** Start — siehe
[postgres/README.md](../postgres/README.md) für das vollständige Bild,
einschließlich der Least-Privilege-Rechtematrix, die regelt, was jeder Dienst in
`crm_db` tun darf.

Die vorhandene Schemadatei jedes Dienstes wird unverändert wiederverwendet:

| Datenbank | Angewendetes Schema |
|---|---|
| `crm_db` | `crm-backend/tests/sql/init.sql` (DDL + Entwicklungs-Seed-Daten) |
| `allocation_key_local` | `allocation-key-generation/scripts/sql/schema.sql` |
| `simulation_key_local` | `simulation-key/scripts/sql/schema.sql` |
| `news_board_local` | `news-board/scripts/sql/schema.sql` |
| `billing_local` | `billing/scripts/sql/schema.sql` |
| `administrative_document_local` | `administrative-document/scripts/sql/schema.sql` + zugehörige Seeds |
| `live_data_local` | `live-data/scripts/sql/schema.sql` |

`crm-backend/database_script/init.sql` ist das reine DDL-Gegenstück für die
Produktion; der Entwicklungs-Stack wendet es nicht an.

Live Data ist für Test Community in den Seed-Daten ausgeschaltet: Solange es
nicht eingeschaltet ist, bleibt die Live-Data-Seite verborgen und ihre API
antwortet mit 403. Schalten Sie es als ADMIN auf der Seite Zusatzdienste ein,
oder führen Sie `./scripts/verify-live-ingest.sh` aus, das Test Community
abonniert und abonniert lässt.

Keycloak behält seine **eigene** Instanz (`keycloak-db`, Port 8081) und
initialisiert aus `keycloak/realm/dev-config.template.json` (gerendert von
`keycloak-config`) einen Basis-Realm. Ein Import berührt einen bereits
vorhandenen Realm nie: Die Einstellungen, die auch ein bestehender Realm braucht,
wendet der One-Shot `keycloak-realm-sync` nach jedem Start an (siehe
`keycloak/realm-sync/sync-realm.sh`).

⚠️ **Wichtig**: Die Datenbanken **sind nicht persistent**. Die Daten gehen bei
jedem Neustart der Container verloren. Diese Konfiguration ist für Entwicklung
und Tests geeignet.

Wenn Sie das Datenbankschema ändern möchten, bearbeiten Sie die entsprechenden
SQL-Dateien, bevor Sie die Dienste starten.

### Konfigurationsgenerierung

Einige Konfigurationen werden automatisch über die Dienste des Profils `init`
generiert (siehe [Architektur](#architektur)), zum Beispiel:

- `swagger-doc-gen`: erzeugt `./krakend/config/swagger.yaml`
- `live-data-doc-gen`: erzeugt `./krakend/config/live.json` und
  `./krakend/config/live-public.json` — zwei Spezifikationen aus einem Dienst,
  weil das Gateway die JWT-Prüfung pro Diensteintrag aktiviert und die
  öffentliche Registrierungsroute einen Eintrag ohne sie braucht
- `krakend-config`: erzeugt `./krakend/config/krakend.json`
- `crm-frontend-config`: erzeugt `./crm-frontend-config/config.json`

Um nur die Konfigurationsgenerierung auszuführen:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile init up --build
```

Wenn die Container des Profils `init` fertig sind, können Sie sie stoppen mit:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile init down
```

Starten Sie anschließend den vollständigen Stack wie gewohnt.

## Betrieb

### Empfohlener Wrapper

Ein Wrapper steht zur Verfügung, um den gesamten Stack mit den
Docker-Compose-Profilen `init` und `dev` zu steuern: `./docker-stack.sh`
(bzw. `docker-stack.bat` unter Windows).

Falls nötig, machen Sie ihn ausführbar:

```bash
chmod +x ./docker-stack.sh
```

Hauptbefehle:

```bash
./docker-stack.sh start
./docker-stack.sh stop
./docker-stack.sh restart
./docker-stack.sh sync-realm
./docker-stack.sh verify
```

`sync-realm` wendet die Einstellungen des Keycloak-Realms erneut an, die ein
Import nicht erreicht: den Scope `kc-admin-api`, den das Backend für seine
Verwaltungsaufrufe braucht, die Anbieter der Social-Anmeldung aus
`.env.dev.local` und den Anzeigenamen des Realms (OptimCE), falls er noch
keinen hat. `start` führt es selbst aus. Es gibt Keycloak auch den SMTP-Server
für seine eigenen E-Mails („Passwort vergessen“) aus `KEYCLOAK_SMTP_*`: in der
Entwicklung ist das Mailpit, zu lesen unter http://localhost:8007.

`verify` belegt die Isolation der Datenbanken: dass kein Dienst die Datenbank eines
anderen erreicht und dass jeder CRM-Schreibzugriff, der ihm *gewährt* ist, wirklich
ankommt. Der zweite Teil ist wichtig, weil die Annexe ihre eigenen Audit- und
Benachrichtigungsfehler verschlucken — ein fehlendes Recht liefert HTTP 200 und
verliert die Zeile stillschweigend. Siehe [postgres/README.md](../postgres/README.md).

Der Ablauf führt automatisch aus:

1. das Profil `init` zur Generierung der Konfigurationen
2. das Stoppen des Profils `init`
3. den Start des Profils `dev` im Detached-Modus
4. die Synchronisierung des Keycloak-Realms (`keycloak-realm-sync`)

Mit `--skip-init` überspringt das Skript die `init`-Schritte und startet direkt
das Profil `dev`.

Verfügbare Optionen für `start` und `restart`:

```bash
./docker-stack.sh start --no-pull
./docker-stack.sh start --no-build
./docker-stack.sh start --build
./docker-stack.sh start --skip-init
```

Verfügbare Optionen für `start`, `stop` und `restart`:

```bash
./docker-stack.sh start -s swagger-doc-gen
./docker-stack.sh stop --service krakend
./docker-stack.sh restart -s keycloak
```

Mit `-s` / `--service` zielt der Wrapper nur auf den angegebenen Dienst statt
auf den gesamten Stack. Bei `stop` wird ein `docker compose stop <service>`
ausgeführt.

Verhalten des Wrappers:

- Erkennt automatisch `docker-compose` oder `docker compose`
- Prüft, ob der Docker-Dienst läuft
- Führt das Profil `init` aus (Konfigurationsgenerierung) und stoppt es
  anschließend, außer bei `--skip-init`
- Führt das Profil `dev` im Detached-Modus aus
- Verwendet `.env.dev` und `docker-compose.dev.yml`

Dieses Skript ist die empfohlene Methode für standardmäßige
Start-/Stopp-/Neustart-Vorgänge.

### Dienste manuell starten

Um alle Dienste zu starten, verwenden Sie folgenden Befehl:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up
```

Für den Detached-Modus (Hintergrund):

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up -d
```

Um die Images vor dem Start neu zu bauen:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up --build
```

### Dienste manuell stoppen

Um alle Dienste zu stoppen:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev down
```

Um die Datenbanken vollständig zurückzusetzen, stoppen und entfernen Sie die
Container:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev down
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up
```

Die Initialisierungsskripte werden beim nächsten Start automatisch erneut
ausgeführt.

## Zugriff auf die Dienste

| Dienst | Host-Port | Container-Port | Protokoll | Verwendung |
|---|---:|---:|---|---|
| `mosquitto` | `127.0.0.1:1883` | `1883` | `tcp` | MQTT-Broker (Live Data), unverschlüsselt — nur Loopback |
| `greenmail` | `3025` | `3025` | `tcp` | Testpostfach für die Entwicklung (SMTP) |
| `allocation-key-generation` | `8002` | `8000` | `tcp` | API für Verteilungsschlüssel |
| `simulation-key` | `8003` | `8000` | `tcp` | Simulations-API |
| `optimce-news-board` | `8004` | `8000` | `tcp` | News-Board-API |
| `billing` | `8005` | `8000` | `tcp` | Rechnungs-API |
| `administrative-document` | `8006` | `8000` | `tcp` | API für Verwaltungsdokumente |
| `mailpit` | `8007` | `8025` | `tcp` | E-Mail-Catcher für die Entwicklung (Weboberfläche) |
| `live-data` | `8008` | `8000` | `tcp` | Live-Data-API |
| `signature` | `8009` | `8000` | `tcp` | Signatur-API |
| `postgres` | `8080` | `5432` | `tcp` | PostgreSQL — acht logische Datenbanken (crm_db, billing_local, …) |
| `keycloak-db` | `8081` | `5432` | `tcp` | PostgreSQL Keycloak |
| `keycloak` | `8082` | `8080` | `tcp` | Keycloak-Authentifizierung |
| `jaeger` | `8084` | `6831` | `udp` | Jaeger-Collector |
| `jaeger` | `8085` | `16686` | `tcp` | Jaeger-UI |
| `krakend` | `8086` | `8080` | `tcp` | API-Gateway |
| `reverse-proxy` | `8087` | `80` | `tcp` | HTTP-Reverse-Proxy |
| `reverse-proxy` | `8088` | `443` | `tcp` | HTTPS-Reverse-Proxy |
| `crm-backend` | `127.0.0.1:8089` | `80` | `tcp` | Backend-API — nur Loopback |
| `crm-frontend` | `8090` | `80` | `tcp` | Frontend-Oberfläche |
| `minio` | `8091` | `9000` | `tcp` | MinIO-API |
| `minio` | `8092` | `9001` | `tcp` | MinIO-Konsole |
| `redis` | `127.0.0.1:8093` | `6379` | `tcp` | Redis (Echtzeit) — nur Loopback |
| `nats` | `8094` | `4222` | `tcp` | NATS-Client |
| `nats` | `8095` | `8222` | `tcp` | NATS-Monitoring |
| `best-address` | `127.0.0.1:8096` | `8080` | `tcp` | BeST-Adress-API — nur Loopback |
| `dso-lookup` | `127.0.0.1:8097` | `8000` | `tcp` | VNB-Such-API — nur Loopback |

`mosquitto` ist auf dem Host **nur über Loopback** veröffentlicht
(`127.0.0.1:1883`): Der Entwicklungs-Listener ist unverschlüsselt, und ein
einfaches `1883:1883` würde auf allen Schnittstellen lauschen und den Broker in
Ihr lokales Netz stellen. Er ist für Werkzeuge gedacht, die auf dem Host laufen,
etwa den Konnektor-Simulator; in Produktion verwenden Geräte Port 8883 mit TLS,
den der Entwicklungs-Broker nicht hat. `live-data-worker` und
`live-data-scheduler` veröffentlichen keinen Port.

## Übersetzungen

OptimCE ist auf **Französisch, Englisch, Niederländisch und Deutsch**
verfügbar. Jeder Dienst pflegt seinen eigenen Nachrichtenkatalog im eigenen
Repository — die Oberflächentexte des Frontends sowie die API-Fehlermeldungen
von Backend und Python-Diensten — durchgehend als verschachteltes JSON.

Diese Kataloge werden auf [Weblate](https://weblate.org/) übersetzt, einer
freien webbasierten Plattform für kontinuierliche Lokalisierung, die OptimCE im
Rahmen ihres Libre-Tarifs für freie Software kostenlos hostet. Das dortige
Projekt `optimce` enthält eine Komponente je Repository, und Weblate committet
freigegebene Übersetzungen direkt zurück in das jeweilige Dienst-Repository.

**[OptimCE auf Weblate übersetzen →](https://hosted.weblate.org/engage/optimce/)**

Die übersetzten Fassungen dieser README (`docs/README.fr.md`,
`docs/README.de.md`, `docs/README.nl.md`) werden von Hand gepflegt und sind
nicht Teil des Weblate-Projekts.

## Mitwirken

Beiträge sind willkommen! Bitte lesen Sie die
[Contributing-Richtlinien](../CONTRIBUTING.md) und unseren
[Verhaltenskodex](../CODE_OF_CONDUCT.md) (auf Englisch), bevor Sie ein Issue
oder einen Pull Request eröffnen.

## Sicherheit

Um eine Sicherheitslücke zu melden, folgen Sie bitte der
[Sicherheitsrichtlinie](../SECURITY.md) — eröffnen Sie kein öffentliches Issue.

## Lizenz

Dieses Projekt ist unter der [Apache-Lizenz 2.0](../LICENSE) lizenziert.
