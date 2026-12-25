#!/bin/bash
S=/root/.cka-prep
M=/etc/kubernetes/manifests/kube-apiserver.yaml
if [[ -f $S/q14-kube-apiserver.yaml ]]; then
  if ! cmp -s $S/q14-kube-apiserver.yaml $M; then
    cp $S/q14-kube-apiserver.yaml $M
    echo "kube-apiserver manifest restored"
    sleep 15
  fi
  timeout 240 bash -c 'until kubectl get --raw=/readyz >/dev/null 2>&1; do sleep 5; done' \
    && echo "kube-apiserver is healthy" || echo "WARNING: kube-apiserver not healthy yet"
  rm -f $S/q14-kube-apiserver.yaml
fi
rm -f /root/kube-apiserver.yaml.bak
echo "[OK] Question 14 cleanup complete"
