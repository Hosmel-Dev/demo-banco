#!/bin/sh
set -eu
umask 077
export AWS_PAGER=""

read_secret() {
  aws secretsmanager get-secret-value \
    --secret-id "$1" --query SecretString --output text
}

db_secret=$(read_secret "${ACCOUNT_DB_SECRET_ID:?Falta ACCOUNT_DB_SECRET_ID}")
SPRING_R2DBC_USERNAME=$(printf '%s' "$db_secret" | jq -er '.username')
SPRING_R2DBC_PASSWORD=$(printf '%s' "$db_secret" | jq -er '.password')
unset db_secret
export SPRING_R2DBC_USERNAME SPRING_R2DBC_PASSWORD

read_secret "${ACCOUNT_JWT_PRIVATE_SECRET_ID:?Falta ACCOUNT_JWT_PRIVATE_SECRET_ID}" \
  > /tmp/account-private.pem
BANK_INTERNAL_DEBIT_KEY=$(read_secret "${BANK_INTERNAL_KEY_SECRET_ID:?Falta BANK_INTERNAL_KEY_SECRET_ID}")
export BANK_INTERNAL_DEBIT_KEY

exec java -jar /opt/account/app.jar
