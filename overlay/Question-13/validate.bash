#!/bin/bash
source "$(dirname "$0")/../lib.bash"
H=$(cat $STATE_DIR/q13-host 2>/dev/null || first_worker); export H SSH
header "13: cri-dockerd (on $H)"
echo "  The checker runs on $(hostname) and checks machine $H over ssh."
echo "  Do the task on $H (ssh $H), then run: cka check 13"
echo
check "machine $H is reachable over ssh" $SSH -n "$H" true
# quiet ssh; only the last line counts (a login banner or .bashrc output on the remote must not matter)
r() { $SSH -o LogLevel=ERROR -T -n "$H" "$@"; }
v() { r "PATH=\$PATH:/usr/sbin:/sbin sysctl -n $1" 2>/dev/null | tail -n1 | tr -d '\r[:space:]'; }
export -f r v
check "package cri-dockerd is installed (dpkg)" r 'dpkg -s cri-dockerd | grep -q "Status: install ok installed"'
check "cri-docker service is enabled" r 'systemctl is-enabled cri-docker.service || systemctl is-enabled cri-docker.socket'
check "cri-docker service is running" r 'systemctl is-active cri-docker.service'
check "net.bridge.bridge-nf-call-iptables = 1" bash -c '[[ "$(v net.bridge.bridge-nf-call-iptables)" == "1" ]]'
check "net.ipv6.conf.all.forwarding = 1" bash -c '[[ "$(v net.ipv6.conf.all.forwarding)" == "1" ]]'
check "net.ipv4.ip_forward = 1" bash -c '[[ "$(v net.ipv4.ip_forward)" == "1" ]]'
check "net.netfilter.nf_conntrack_max = 131072" bash -c '[[ "$(v net.netfilter.nf_conntrack_max)" == "131072" ]]'
if (( FAIL )); then
  echo "  --- values on $H:"
  for k in net.bridge.bridge-nf-call-iptables net.ipv6.conf.all.forwarding net.ipv4.ip_forward net.netfilter.nf_conntrack_max; do
    echo "    $k = $(v $k)"
  done
  echo "    cri-dockerd package: $(r 'dpkg-query -W -f="\${Status}" cri-dockerd 2>/dev/null' | tail -n1)"
fi
footer
