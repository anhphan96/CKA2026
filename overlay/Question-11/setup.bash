#!/bin/bash
# Q11: install a CNI. On a flannel cluster (iximiuz k8s-omni) flannel is backed up and removed, so the
# cluster really needs a CNI again. On other clusters (Killercoda: Cilium) the CNI is left alone and only
# the tigera-operator part is checked.
set -e
source "$(dirname "$0")/../lib.bash" >/dev/null
S=/root/.cka-prep
if kubectl get ns kube-flannel >/dev/null 2>&1; then
  echo flannel > $S/q11-mode
  {
    kubectl get ns kube-flannel -o yaml; echo ---
    kubectl -n kube-flannel get sa,cm,ds -o yaml; echo ---
    kubectl get clusterrole flannel -o yaml; echo ---
    kubectl get clusterrolebinding flannel -o yaml
  } > $S/q11-flannel-raw.yaml
  # drop server-side fields so the backup can be re-applied later
  python3 - $S/q11-flannel-raw.yaml > $S/q11-flannel.yaml <<'PY'
import sys, yaml
out = []
for doc in yaml.safe_load_all(open(sys.argv[1])):
    if not doc:
        continue
    items = doc.get("items", [doc]) if doc.get("kind") == "List" else [doc]
    for o in items:
        o.pop("status", None)
        m = o.get("metadata", {})
        for k in ("resourceVersion", "uid", "creationTimestamp", "managedFields", "generation", "selfLink"):
            m.pop(k, None)
        (m.get("annotations") or {}).pop("kubectl.kubernetes.io/last-applied-configuration", None)
        (m.get("annotations") or {}).pop("deprecated.daemonset.template.generation", None)
        out.append(o)
print(yaml.safe_dump_all(out))
PY
  kubectl delete ns kube-flannel --wait=true --timeout=180s
  kubectl delete clusterrolebinding flannel --ignore-not-found
  kubectl delete clusterrole flannel --ignore-not-found
  for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
    CMD='rm -f /etc/cni/net.d/*flannel*; ip link delete cni0 2>/dev/null; ip link delete flannel.1 2>/dev/null; true'
    if [[ "$N" == "$(hostname)" ]]; then bash -c "$CMD"; else $SSH -n "$N" "$CMD"; fi
  done
  echo "flannel removed: the cluster has no CNI now"
else
  echo other > $S/q11-mode
  echo "this cluster does not use flannel: the existing CNI is kept"
fi
