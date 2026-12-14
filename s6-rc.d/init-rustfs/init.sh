#!/command/with-contenv bash
set -euo pipefail

volumes="${RUSTFS_VOLUMES:-/var/lib/rustfs}"
logdir="${RUSTFS_OBS_LOG_DIRECTORY:-/var/log/rustfs}"

install -d -o rustfs -g rustfs -m 0750 "${logdir}"
for vol in ${volumes}; do
  install -d -o rustfs -g rustfs -m 0750 "${vol}"
done
