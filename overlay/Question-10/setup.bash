#!/bin/bash
set -e
S=/root/.cka-prep; mkdir -p $S
if kubectl -n kube-system get deploy metrics-server >/dev/null 2>&1; then touch $S/q10-had-ms; else rm -f $S/q10-had-ms; fi
cd /root && bash "$UPSTREAM_DIR/Question-10/LabSetUp.bash"
