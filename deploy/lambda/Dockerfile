# syntax=docker/dockerfile:1

FROM maven:3.9.9-eclipse-temurin-21 AS build
RUN apt-get update \
    && apt-get install -y --no-install-recommends openssl \
    && rm -rf /var/lib/apt/lists/*

ARG MODULE
ARG TEST_R2DBC_URL
WORKDIR /build
COPY ${MODULE}/pom.xml .
COPY ${MODULE}/src ./src

RUN --mount=type=cache,target=/root/.m2 \
    set -eu; \
    keys=$(mktemp -d); \
    trap 'rm -rf "$keys"' EXIT; \
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$keys/private.pem"; \
    openssl pkey -in "$keys/private.pem" -pubout -out "$keys/public.pem"; \
    SPRING_CLOUD_CONFIG_ENABLED=false \
    SPRING_CONFIG_IMPORT=optional:classpath:ci.yml \
    SPRING_FLYWAY_ENABLED=false \
    SPRING_R2DBC_POOL_INITIAL_SIZE=0 \
    MANAGEMENT_TRACING_EXPORT_ZIPKIN_ENABLED=false \
    SPRING_R2DBC_URL="$TEST_R2DBC_URL" \
    SPRING_R2DBC_USERNAME=ci \
    SPRING_R2DBC_PASSWORD=ci-only \
    BANK_JWT_PUBLICKEY="$keys/public.pem" \
    BANK_JWT_PRIVATEKEY="$keys/private.pem" \
    BANK_INTERNAL_DEBIT_KEY=ci-only \
    WEB_CLIENT_ACCOUNT=http://127.0.0.1:8100/v1 \
    mvn -B -ntp clean verify

FROM public.ecr.aws/awsguru/aws-lambda-adapter:1.1.0 AS adapter

FROM eclipse-temurin:21-jre-alpine AS runtime
RUN apk add --no-cache aws-cli jq ca-certificates \
    && wget -qO /rds-ca.pem https://truststore.pki.rds.amazonaws.com/us-east-2/us-east-2-bundle.pem

COPY --from=adapter /lambda-adapter /opt/extensions/lambda-adapter

ENV AWS_LWA_READINESS_CHECK_PATH=/actuator/health \
    AWS_LWA_READINESS_CHECK_HEALTHY_STATUS=200 \
    AWS_LWA_ASYNC_INIT=true \
    SPRING_CLOUD_CONFIG_ENABLED=false \
    JAVA_TOOL_OPTIONS=-Djava.io.tmpdir=/tmp

FROM runtime AS account
WORKDIR /opt/account
COPY --from=build /build/target/*.jar app.jar
COPY --from=runtime /rds-ca.pem ./rds-ca.pem
COPY deploy/lambda/public.pem deploy/lambda/account/settings.yaml ./
COPY --chmod=755 deploy/lambda/account/start.sh ./start.sh

ENV AWS_LWA_PORT=8100 \
    SPRING_CONFIG_IMPORT=file:/opt/account/settings.yaml

ENTRYPOINT ["/bin/sh", "/opt/account/start.sh"]

FROM runtime AS transaction
WORKDIR /app
COPY --from=build /build/target/*.jar app.jar
COPY --from=runtime /rds-ca.pem /app/certs/us-east-2-bundle.pem
COPY deploy/lambda/public.pem deploy/lambda/transaction/lambda.yaml ./
COPY config-repo/transaction-service-docker.yml ./
COPY --chmod=755 deploy/lambda/transaction/start.sh ./start.sh

ENV AWS_LWA_PORT=8101 \
    BANK_JWT_PUBLIC_KEY=/app/public.pem \
    SPRING_CONFIG_IMPORT=file:/app/transaction-service-docker.yml,file:/app/lambda.yaml

ENTRYPOINT ["/bin/sh", "/app/start.sh"]