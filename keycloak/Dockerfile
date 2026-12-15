# Build Keycloak theme
FROM maven:3.9-eclipse-temurin-17@sha256:1a352420f7aba21f5ad08df31bab55f74c013fb491f1ae8ab1dd7ff9ed698584 AS theme-builder
WORKDIR /app

RUN apt-get update -qq && apt-get install -y -qq nodejs npm

COPY optimce-keycloak-theme/package.json optimce-keycloak-theme/package-lock.json* ./
RUN npm install

COPY optimce-keycloak-theme/ .
# The jar is natively the `optimce` login theme (themeName in vite.config.ts):
# no rename/repackage stage any more. Fail the build if that ever regresses,
# since the realm's loginTheme would then silently fall back to the default.
RUN npm run build-keycloak-theme && \
    jar tf dist_keycloak/keycloak-theme-for-kc-all-other-versions.jar \
        | grep -qx 'theme/optimce/login/theme.properties'

# Build kc-groupid-mapper
FROM maven:3.9.6-eclipse-temurin-17@sha256:29a1658b1f3078e07c2b17f7b519b45eb47f65d9628e887eac45a8c5c8f939d4 AS builder
WORKDIR /app

COPY kc-groupid-mapper/pom.xml .
RUN mvn -B -q -e -DskipTests dependency:go-offline

COPY kc-groupid-mapper/src ./src
RUN mvn -B -q -DskipTests package

# Final stage. The same digest pins keycloak-realm-sync in docker-compose.dev.yml:
# bump both together. 26.8.2 is the first image with the patched JDK 21.0.13.1
# (CVE-2026-114938, "Java4Shell").
FROM quay.io/keycloak/keycloak:26.8.2@sha256:7e66a96e4739239070aeaf72e4c5decf0f7f682cfc725b9f7ea2b336eaba38b3
WORKDIR /opt/keycloak
COPY --from=theme-builder /app/dist_keycloak/keycloak-theme-for-kc-all-other-versions.jar /opt/keycloak/providers/
COPY --from=builder /app/target/kc-groupid-mapper-*.jar /opt/keycloak/providers/
RUN /opt/keycloak/bin/kc.sh build
