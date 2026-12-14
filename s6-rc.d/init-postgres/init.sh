#!/command/with-contenv bash
set -euo pipefail

pg_ver="$(ls -1 /usr/lib/postgresql | sort -V | tail -n 1)"
if [[ -z "${pg_ver}" ]]; then
  echo "ERROR: No PostgreSQL version found under /usr/lib/postgresql" >&2
  exit 1
fi

pg_bin="/usr/lib/postgresql/${pg_ver}/bin"
pg_data="${POSTGRES_DATA_DIR:-/var/lib/postgresql/${pg_ver}/main}"

install -d -o postgres -g postgres -m 2775 /run/postgresql
install -d -o postgres -g postgres -m 0700 "${pg_data}"

if [[ ! -f "${pg_data}/PG_VERSION" ]]; then
  echo "Initializing PostgreSQL ${pg_ver} data directory in ${pg_data}..."
  s6-setuidgid postgres "${pg_bin}/initdb" \
    -D "${pg_data}" \
    --encoding=UTF8 \
    --locale=C.UTF-8 \
    --auth-host=trust
fi

# postgres/run reads /etc/postgresql/<ver>/main, so its pg_hba.conf is the one that applies.
# Loopback-only trust keeps default project .env files (passwordless DATABASE_URL) working.
pg_hba="/etc/postgresql/${pg_ver}/main/pg_hba.conf"
if [[ -f "${pg_hba}" ]]; then
  sed -i -E 's#^(host[[:space:]]+all[[:space:]]+all[[:space:]]+(127\.0\.0\.1/32|::1/128)[[:space:]]+)scram-sha-256#\1trust#' "${pg_hba}"
  chown postgres:postgres "${pg_hba}"
  chmod 0640 "${pg_hba}"
fi
