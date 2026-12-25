#!/bin/bash
set -e
S=/root/.cka-prep; mkdir -p $S
# remember whether the Gateway API CRDs were already there (cleanup only removes what this lab added)
if kubectl get crd gateways.gateway.networking.k8s.io >/dev/null 2>&1; then touch $S/q3-had-gwapi; else rm -f $S/q3-had-gwapi; fi
cd /root && bash "$UPSTREAM_DIR/Question-3/LabSetUp.bash"
