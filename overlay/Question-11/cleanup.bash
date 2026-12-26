#!/bin/bash
source "$(dirname "$0")/../lib.bash" >/dev/null
S=/root/.cka-prep
MODE=$(cat $S/q11-mode 2>/dev/null || echo other)
URL=https://raw.githubusercontent.com/projectcalico/calico/v3.28.2/manifests/tigera-operator.yaml
kubectl delete pod q11-test --ignore-not-found --force --grace-period=0 2>/dev/null
HAD_CALICO=no
kubectl get ns calico-system >/dev/null 2>&1 && HAD_CALICO=yes
# remove Calico (operator-managed resources first, then the operator)
if kubectl get crd installations.operator.tigera.io >/dev/null 2>&1; then
  kubectl delete apiserver --all --ignore-not-found --timeout=120s 2>/dev/null
  kubectl delete installation --all --ignore-not-found --timeout=180s 2>/dev/null
  timeout 180 bash -c 'while kubectl get ns calico-system >/dev/null 2>&1; do sleep 5; done'
fi
kubectl delete -f $URL --ignore-not-found --timeout=180s >/dev/null 2>&1
kubectl delete ns calico-system calico-apiserver tigera-operator --ignore-not-found --timeout=120s 2>/dev/null
kubectl get crd -o name | grep -E 'projectcalico.org|tigera.io' | xargs -r kubectl delete --ignore-not-found --timeout=120s
# a Calico Installation was created on top of the cluster CNI: remove what calico-node left on the nodes
if [[ "$HAD_CALICO" == "yes" ]]; then
  for N in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
    CMD='rm -f /etc/cni/net.d/*calico*; rm -rf /var/lib/calico /var/run/calico /var/log/calico
      for L in $(ip -o link show | awk -F": " "{print \$2}" | cut -d@ -f1 | grep -E "^(cali|vxlan\.calico|tunl0)"); do ip link delete "$L" 2>/dev/null; done
      ip route show | grep -E "^blackhole|proto (bird|80)" | while read -r R; do ip route del $R 2>/dev/null; done
      for T in iptables iptables-legacy iptables-nft ip6tables ip6tables-legacy ip6tables-nft; do
        command -v $T-save >/dev/null || continue
        $T-save 2>/dev/null | grep -qi cali || continue
        $T-save | grep -iv cali | $T-restore
      done
      true'
    if [[ "$N" == "$(hostname)" ]]; then bash -c "$CMD"; else $SSH -n "$N" "$CMD"; fi
  done
  kubectl -n kube-system rollout restart ds kube-proxy 2>/dev/null && \
    kubectl -n kube-system rollout status ds kube-proxy --timeout=180s
  if kubectl get ns kube-flannel >/dev/null 2>&1; then
    kubectl -n kube-flannel rollout restart ds kube-flannel-ds 2>/dev/null && \
      kubectl -n kube-flannel rollout status ds kube-flannel-ds --timeout=180s
  fi
  # Pods that got their IP from Calico need a new one
  for NS in $(kubectl get ns -o jsonpath='{.items[*].metadata.name}'); do
    kubectl -n "$NS" get pod -o jsonpath='{range .items[?(@.spec.hostNetwork!=true)]}{.metadata.name}{"\n"}{end}' \
      | xargs -r kubectl -n "$NS" delete pod --wait=false 2>/dev/null
  done
  kubectl wait node --all --for=condition=Ready --timeout=180s
  kubectl -n kube-system rollout status deploy coredns --timeout=180s
fi
# an older version of this lab removed flannel: put it back if a backup is still there
if [[ "$MODE" == "flannel" && -f $S/q11-flannel.yaml ]] && ! kubectl get ns kube-flannel >/dev/null 2>&1; then
  kubectl apply -f $S/q11-flannel.yaml
fi
rm -f $S/q11-mode $S/q11-flannel-raw.yaml $S/q11-flannel.yaml
echo "[OK] Question 11 cleanup complete"
