#!/command/with-contenv bash
set -euo pipefail

datadir="${MYSQL_DATADIR:-/var/lib/mysql}"
rundir="/run/mysqld"

install -d -o mysql -g mysql -m 0755 "${rundir}"
install -d -o mysql -g mysql -m 0750 "${datadir}"

if [[ -z "$(ls -A "${datadir}" 2>/dev/null)" ]]; then
  echo "Initializing MySQL data directory in ${datadir}..."
  mysqld --initialize-insecure --user=mysql --datadir="${datadir}"
fi
