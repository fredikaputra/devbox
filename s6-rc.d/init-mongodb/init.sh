#!/command/with-contenv bash
set -euo pipefail

datadir="${MONGODB_DBPATH:-/var/lib/mongodb}"
logdir="/var/log/mongodb"
conf="/etc/mongod.conf"

install -d -o mongodb -g mongodb -m 0755 "${datadir}" "${logdir}"

if [[ -f "${conf}" ]] && grep -qE '^[[:space:]]*fork:[[:space:]]*true([[:space:]]|$)' "${conf}"; then
  sed -i -E 's/^([[:space:]]*fork:[[:space:]]*)true/\1false/' "${conf}"
fi
