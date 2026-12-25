#!/bin/bash
source "$(dirname "$0")/../lib.bash"
header "5: StorageClass"
sc() { kubectl get sc local-storage -o jsonpath="$1"; }
export -f sc
check "StorageClass local-storage exists" kubectl get sc local-storage
check "provisioner rancher.io/local-path" bash -c '[[ "$(sc "{.provisioner}")" == "rancher.io/local-path" ]]'
check "volumeBindingMode WaitForFirstConsumer" bash -c '[[ "$(sc "{.volumeBindingMode}")" == "WaitForFirstConsumer" ]]'
check "local-storage is the default StorageClass" \
  bash -c '[[ "$(sc "{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}")" == "true" ]]'
check "no other StorageClass is default" \
  bash -c '[[ -z "$(kubectl get sc -o jsonpath="{range .items[*]}{.metadata.name}={.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{\"\n\"}{end}" | grep "=true" | grep -v "^local-storage=")" ]]'
footer
