#!/bin/sh
set -eu
export AWS_PAGER=""
: "${SPRING_R2DBC_URL:?Falta SPRING_R2DBC_URL}"
: "${ACCOUNT_SERVICE_URL:?Falta ACCOUNT_SERVICE_URL}"

read_secret() {
  aws secretsmanager get-secret-value --region "${AWS_REGION:-us-east-2}" \
    --secret-id "$1" --query SecretString --output text
}

db_secret=$(read_secret demo-banco/transaction/db)
SPRING_R2DBC_USERNAME=$(printf '%s' "$db_secret" | jq -er '.username | select(. == "transaction_app")')
SPRING_R2DBC_PASSWORD=$(printf '%s' "$db_secret" | jq -er '.password | select(type == "string" and length > 0)')
unset db_secret

BANK_INTERNAL_DEBIT_KEY=$(read_secret demo-banco/shared/internal-key)
if [ -z "$BANK_INTERNAL_DEBIT_KEY" ] || [ "$BANK_INTERNAL_DEBIT_KEY" = None ]; then
  printf '%s\n' 'El secreto compartido debe contener texto.' >&2
  exit 1
fi

export SPRING_R2DBC_USERNAME SPRING_R2DBC_PASSWORD BANK_INTERNAL_DEBIT_KEY
exec java -jar /app/app.jar
