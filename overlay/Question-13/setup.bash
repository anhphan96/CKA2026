#!/bin/bash
# Q13 needs Docker: on iximiuz it runs on dev-machine (not a cluster node), elsewhere on the first worker.
set -e
source "$(dirname "$0")/../lib.bash" >/dev/null
S=/root/.cka-prep
H=$(first_worker)
getent hosts dev-machine >/dev/null && $SSH -n dev-machine true 2>/dev/null && H=dev-machine
echo "$H" > $S/q13-host
echo "Question 13 host: $H"
$SSH "$H" bash -s <<'REMOTE'
set -e
export DEBIAN_FRONTEND=noninteractive
for k in net.bridge.bridge-nf-call-iptables net.ipv6.conf.all.forwarding net.ipv4.ip_forward net.netfilter.nf_conntrack_max; do
  echo "$k=$(sysctl -n $k 2>/dev/null)"
done > /root/.q13-sysctl
# cri-dockerd talks to Docker: install it on a machine that is not a cluster node
if [[ "$(hostname)" == dev-machine ]] && ! command -v docker >/dev/null; then
  apt-get update -qq && apt-get install -y -qq docker.io >/dev/null
  systemctl enable --now docker
fi
curl -fsSL -o /root/cri-dockerd.deb \
  https://github.com/Mirantis/cri-dockerd/releases/download/v0.3.20/cri-dockerd_0.3.20.3-0.debian-bullseye_amd64.deb
ls -la /root/cri-dockerd.deb
REMOTE
