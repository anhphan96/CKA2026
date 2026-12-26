#!/bin/bash
# Q11: the question only asks to pick the CNI with NetworkPolicy support (Calico) and install it from the
# tigera-operator manifest. The cluster keeps its own CNI (flannel on iximiuz, Cilium on Killercoda),
# so Pods keep their network during this question and the following ones.
source "$(dirname "$0")/../lib.bash" >/dev/null
S=/root/.cka-prep
echo keep > $S/q11-mode
echo "The cluster keeps its current CNI. Install Calico from the tigera-operator manifest."
