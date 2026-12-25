#!/bin/bash
S=/root/.cka-prep
kubectl delete sc local-storage --ignore-not-found
if [[ -f $S/q5-defaults ]]; then
  while IFS='=' read -r NAME VAL; do
    [[ -z "$NAME" ]] && continue
    kubectl get sc "$NAME" >/dev/null 2>&1 || continue
    if [[ -n "$VAL" ]]; then
      kubectl annotate sc "$NAME" --overwrite storageclass.kubernetes.io/is-default-class="$VAL"
    else
      kubectl annotate sc "$NAME" storageclass.kubernetes.io/is-default-class-
    fi
  done < $S/q5-defaults
fi
if [[ -f $S/q5-installed-local-path ]]; then
  kubectl delete -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.31/deploy/local-path-storage.yaml --ignore-not-found
fi
rm -f $S/q5-defaults $S/q5-installed-local-path
echo "[OK] Question 5 cleanup complete"
