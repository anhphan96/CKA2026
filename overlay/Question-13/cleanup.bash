#!/bin/bash
source "$(dirname "$0")/../lib.bash" >/dev/null
S=/root/.cka-prep
H=$(cat $S/q13-host 2>/dev/null || true)
[[ -z "$H" ]] && { echo "[OK] Question 13 cleanup complete (not set up)"; exit 0; }
$SSH "$H" bash -s <<'REMOTE'
systemctl disable --now cri-docker.service cri-docker.socket >/dev/null 2>&1
dpkg -P cri-dockerd >/dev/null 2>&1
rm -f /root/cri-dockerd.deb
if [[ -f /root/.q13-sysctl ]]; then
  while IFS='=' read -r K V; do [[ -n "$V" ]] && sysctl -qw "$K=$V"; done < /root/.q13-sysctl
  rm -f /root/.q13-sysctl
fi
true
REMOTE
rm -f $S/q13-host
echo "[OK] Question 13 cleanup complete"
