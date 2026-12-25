#!/bin/bash
source "$(dirname "$0")/../lib.bash"
H=$(cat $STATE_DIR/q13-host 2>/dev/null || first_worker); export H SSH
header "13: cri-dockerd (on $H)"
echo "  The checker runs on $(hostname) and checks machine $H over ssh."
echo "  Do the task on $H (ssh $H), then run: cka check 13"
echo
check "machine $H is reachable over ssh" $SSH -n "$H" true
r() { $SSH -n "$H" "$@"; }
export -f r
check "package cri-dockerd is installed (dpkg)" r 'dpkg -s cri-dockerd | grep -q "Status: install ok installed"'
check "cri-docker service is enabled" r 'systemctl is-enabled cri-docker.service || systemctl is-enabled cri-docker.socket'
check "cri-docker service is running" r 'systemctl is-active cri-docker.service'
check "net.bridge.bridge-nf-call-iptables = 1" bash -c '[[ "$(r sysctl -n net.bridge.bridge-nf-call-iptables)" == "1" ]]'
check "net.ipv6.conf.all.forwarding = 1" bash -c '[[ "$(r sysctl -n net.ipv6.conf.all.forwarding)" == "1" ]]'
check "net.ipv4.ip_forward = 1" bash -c '[[ "$(r sysctl -n net.ipv4.ip_forward)" == "1" ]]'
check "net.netfilter.nf_conntrack_max = 131072" bash -c '[[ "$(r sysctl -n net.netfilter.nf_conntrack_max)" == "131072" ]]'
footer
