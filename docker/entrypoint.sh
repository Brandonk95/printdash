#!/bin/sh
# Starts the bundled CUPS daemon (unless CUPS_SERVER points at an external one), wires the
# scanner config into /data, then runs PrintDash in the foreground.
set -e

mkdir -p "${DATA_DIR:-/data}" "${SCAN_DIR:-/scans}" "${UPLOAD_DIR:-/tmp/printdash-uploads}"

# Scanner config lives in /data so it survives container updates. sane-airscan reads every
# file in /etc/sane.d/airscan.d/, so a symlink is enough.
AIRSCAN_CONF="${AIRSCAN_CONF:-/data/airscan.conf}"
[ -f "$AIRSCAN_CONF" ] || printf '[devices]\n' > "$AIRSCAN_CONF"
ln -sf "$AIRSCAN_CONF" /etc/sane.d/airscan.d/printdash.conf

if [ -z "$CUPS_SERVER" ]; then
  # First start with an empty /etc/cups volume: seed it with the bundled config.
  if [ ! -f /etc/cups/cupsd.conf ]; then
    echo "[printdash] Setting up CUPS config in /etc/cups"
    cp -a /etc/cups.default/. /etc/cups/
  fi
  mkdir -p /run/cups /var/spool/cups /var/cache/cups /var/log/cups
  # Keep cupsd running; restart it if it ever exits.
  ( while true; do /usr/sbin/cupsd -f; echo "[printdash] cupsd exited, restarting in 3s"; sleep 3; done ) &
  # Wait for the socket so the first lpstat calls work.
  i=0; while [ ! -S /run/cups/cups.sock ] && [ $i -lt 50 ]; do sleep 0.2; i=$((i+1)); done
else
  echo "[printdash] Using external CUPS server: $CUPS_SERVER"
fi

exec "$@"
