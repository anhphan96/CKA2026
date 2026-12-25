---
kind: tutorial

title: 'CKA PREP - 17 hands-on labs (Kubernetes 1.37)'

description: |
  17 bài thực hành CKA theo playlist CKA-PREP, mỗi lần một câu, có chấm điểm
  tự động và dọn sạch môi trường khi chuyển câu.

categories:
  - kubernetes

tagz:
  - cka
  - kubeadm
  - certification

createdAt: 2026-12-25
updatedAt: 2026-12-25

playground:
  name: k8s-omni

  startupFiles:
    - path: /root/.ssh/config
      mode: "600"
      owner: "0:0"
      machines: [cplane-01]
      content: |
        Host *
          StrictHostKeyChecking no
          UserKnownHostsFile /dev/null
          LogLevel ERROR

  machines:
    - name: dev-machine
    - name: cplane-01
      users:
        - name: root
          default: true
          welcome: "CKA PREP - run 'cka status' to see the lab progress."
        - name: laborant
    - name: node-01
      users:
        - name: root
          default: true
        - name: laborant
    - name: node-02
      users:
        - name: root
          default: true
        - name: laborant

  tabs:
    - machine: cplane-01
    - machine: node-01
    - machine: node-02
    - machine: dev-machine

tasks:
  init_cplane_sshkey:
    init: true
    machine: cplane-01
    timeout_seconds: 60
    run: |
      # fresh root key for this playground; the public part is served once to the workers
      mkdir -p /root/.ssh && chmod 700 /root/.ssh
      [ -f /root/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N '' -C cka-lab -f /root/.ssh/id_ed25519
      mkdir -p /tmp/cka-pub && cp /root/.ssh/id_ed25519.pub /tmp/cka-pub/key.pub
      setsid nohup python3 -m http.server 8765 --directory /tmp/cka-pub >/dev/null 2>&1 < /dev/null &
      sleep 1

  init_node1_ssh:
    init: true
    machine: node-01
    needs:
      - init_cplane_sshkey
    timeout_seconds: 120
    run: |
      mkdir -p /root/.ssh && chmod 700 /root/.ssh
      curl -fsS --retry 30 --retry-delay 2 --retry-all-errors http://cplane-01:8765/key.pub >> /root/.ssh/authorized_keys
      chmod 600 /root/.ssh/authorized_keys

  init_node2_ssh:
    init: true
    machine: node-02
    needs:
      - init_cplane_sshkey
    timeout_seconds: 120
    run: |
      mkdir -p /root/.ssh && chmod 700 /root/.ssh
      curl -fsS --retry 30 --retry-delay 2 --retry-all-errors http://cplane-01:8765/key.pub >> /root/.ssh/authorized_keys
      chmod 600 /root/.ssh/authorized_keys

  init_dev_ssh:
    init: true
    machine: dev-machine
    needs:
      - init_cplane_sshkey
    timeout_seconds: 120
    run: |
      mkdir -p /root/.ssh && chmod 700 /root/.ssh
      curl -fsS --retry 30 --retry-delay 2 --retry-all-errors http://cplane-01:8765/key.pub >> /root/.ssh/authorized_keys
      chmod 600 /root/.ssh/authorized_keys

  init_cluster_ready:
    init: true
    machine: cplane-01
    needs:
      - init_node1_ssh
      - init_node2_ssh
      - init_dev_ssh
    timeout_seconds: 900
    run: |
      pkill -f 'http.server 8765' || true; rm -rf /tmp/cka-pub
      mkdir -p /root/.kube
      until [ -f /etc/kubernetes/admin.conf ]; do sleep 2; done
      [ -f /root/.kube/config ] || cp /etc/kubernetes/admin.conf /root/.kube/config
      export KUBECONFIG=/root/.kube/config
      # wait for the control plane + both workers to be Ready
      until [ "$(kubectl get nodes --no-headers 2>/dev/null | awk '$2=="Ready"' | wc -l)" -ge 3 ]; do sleep 5; done
      kubectl -n kube-system wait --for=condition=Ready pod -l k8s-app=kube-dns --timeout=300s
      ssh -nT node-01 true && ssh -nT node-02 true && ssh -nT dev-machine true

  init_cka_repo:
    init: true
    machine: cplane-01
    needs:
      - init_cluster_ready
    timeout_seconds: 300
    run: |
      rm -rf /root/CKA-PREP-iximiuz
      git clone --depth 1 https://github.com/anhphan96/CKA-PREP-iximiuz.git /root/CKA-PREP-iximiuz
      chmod +x /root/CKA-PREP-iximiuz/scripts/* /root/CKA-PREP-iximiuz/overlay/*/*.bash
      /root/CKA-PREP-iximiuz/scripts/cka question 1 >/dev/null   # clones the upstream labs
      ln -sf /root/CKA-PREP-iximiuz/scripts/cka /usr/local/bin/cka
      cka help >/dev/null

  init_helm:
    init: true
    machine: cplane-01
    timeout_seconds: 180
    run: |
      if ! command -v helm >/dev/null; then
        case "$(uname -m)" in aarch64|arm64) A=arm64;; *) A=amd64;; esac
        curl -fsSL --retry 3 "https://get.helm.sh/helm-v3.17.3-linux-$A.tar.gz" | tar xz -C /tmp
        install -m 0755 "/tmp/linux-$A/helm" /usr/local/bin/helm
      fi
      helm version --short

  init_q01:
    init: true
    machine: cplane-01
    needs:
      - init_cka_repo
      - init_helm
    timeout_seconds: 900
    run: |
      HOME=/root KUBECONFIG=/root/.kube/config cka goto 1

  verify_q1:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-1
    hintcheck: |
      if [ -f /root/.cka-prep/check-1.log ]; then
        echo "Last check of Question 1:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-1.log | head -6
      fi

  next_q1:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "1" ]; then
        echo "The environment is not on Question 1 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 1 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q2:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-2
    hintcheck: |
      if [ -f /root/.cka-prep/check-2.log ]; then
        echo "Last check of Question 2:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-2.log | head -6
      fi

  next_q2:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "2" ]; then
        echo "The environment is not on Question 2 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 2 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q3:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-3
    hintcheck: |
      if [ -f /root/.cka-prep/check-3.log ]; then
        echo "Last check of Question 3:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-3.log | head -6
      fi

  next_q3:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "3" ]; then
        echo "The environment is not on Question 3 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 3 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q4:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-4
    hintcheck: |
      if [ -f /root/.cka-prep/check-4.log ]; then
        echo "Last check of Question 4:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-4.log | head -6
      fi

  next_q4:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "4" ]; then
        echo "The environment is not on Question 4 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 4 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q5:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-5
    hintcheck: |
      if [ -f /root/.cka-prep/check-5.log ]; then
        echo "Last check of Question 5:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-5.log | head -6
      fi

  next_q5:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "5" ]; then
        echo "The environment is not on Question 5 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 5 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q6:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-6
    hintcheck: |
      if [ -f /root/.cka-prep/check-6.log ]; then
        echo "Last check of Question 6:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-6.log | head -6
      fi

  next_q6:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "6" ]; then
        echo "The environment is not on Question 6 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 6 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q7:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-7
    hintcheck: |
      if [ -f /root/.cka-prep/check-7.log ]; then
        echo "Last check of Question 7:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-7.log | head -6
      fi

  next_q7:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "7" ]; then
        echo "The environment is not on Question 7 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 7 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q8:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-8
    hintcheck: |
      if [ -f /root/.cka-prep/check-8.log ]; then
        echo "Last check of Question 8:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-8.log | head -6
      fi

  next_q8:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "8" ]; then
        echo "The environment is not on Question 8 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 8 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q9:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-9
    hintcheck: |
      if [ -f /root/.cka-prep/check-9.log ]; then
        echo "Last check of Question 9:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-9.log | head -6
      fi

  next_q9:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "9" ]; then
        echo "The environment is not on Question 9 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 9 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q10:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-10
    hintcheck: |
      if [ -f /root/.cka-prep/check-10.log ]; then
        echo "Last check of Question 10:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-10.log | head -6
      fi

  next_q10:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "10" ]; then
        echo "The environment is not on Question 10 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 10 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q11:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-11
    hintcheck: |
      if [ -f /root/.cka-prep/check-11.log ]; then
        echo "Last check of Question 11:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-11.log | head -6
      fi

  next_q11:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "11" ]; then
        echo "The environment is not on Question 11 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 11 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q12:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-12
    hintcheck: |
      if [ -f /root/.cka-prep/check-12.log ]; then
        echo "Last check of Question 12:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-12.log | head -6
      fi

  next_q12:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "12" ]; then
        echo "The environment is not on Question 12 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 12 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q13:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-13
    hintcheck: |
      if [ -f /root/.cka-prep/check-13.log ]; then
        echo "Last check of Question 13:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-13.log | head -6
      fi

  next_q13:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "13" ]; then
        echo "The environment is not on Question 13 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 13 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q14:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-14
    hintcheck: |
      if [ -f /root/.cka-prep/check-14.log ]; then
        echo "Last check of Question 14:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-14.log | head -6
      fi

  next_q14:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "14" ]; then
        echo "The environment is not on Question 14 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 14 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q15:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-15
    hintcheck: |
      if [ -f /root/.cka-prep/check-15.log ]; then
        echo "Last check of Question 15:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-15.log | head -6
      fi

  next_q15:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "15" ]; then
        echo "The environment is not on Question 15 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 15 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q16:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-16
    hintcheck: |
      if [ -f /root/.cka-prep/check-16.log ]; then
        echo "Last check of Question 16:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-16.log | head -6
      fi

  next_q16:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "16" ]; then
        echo "The environment is not on Question 16 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 16 >/dev/null 2>&1 || true
      fi
      cka next

  verify_q17:
    machine: cplane-01
    timeout_seconds: 15
    run: |
      test -f /root/.cka-prep/passed-17
    hintcheck: |
      if [ -f /root/.cka-prep/check-17.log ]; then
        echo "Last check of Question 17:"
        grep -E 'FAIL|Results' /root/.cka-prep/check-17.log | head -6
      fi

  next_q17:
    machine: cplane-01
    timeout_seconds: 1500
    run: |
      export HOME=/root KUBECONFIG=/root/.kube/config
      # the examiner runs this task before anything is typed: wait for NEXT or SKIP
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *) echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      if [ "$CUR" != "17" ]; then
        echo "The environment is not on Question 17 (current: ${CUR:-none}) - nothing to do."
        exit 0
      fi
      if [ "$IN" = "NEXT" ]; then
        cka check 17 >/dev/null 2>&1 || true
      fi
      cka next
---

Bộ 17 bài thực hành CKA dựa trên repo [CameronMetcalfe22/CKA-PREP](https://github.com/CameronMetcalfe22/CKA-PREP) và playlist video đi kèm. Phần chấm điểm, dọn môi trường và điều chỉnh cho playground nằm ở [github.com/anhphan96/CKA-PREP-iximiuz](https://github.com/anhphan96/CKA-PREP-iximiuz).

Trang này chỉ tóm tắt từng câu. Đề gốc đầy đủ được tải từ repo gốc lúc playground khởi động; xem bằng `cka question N`.

- `cplane-01`: control plane, nơi làm bài (đăng nhập `root`)
- `node-01`, `node-02`: worker
- `dev-machine`: dùng cho Question 13

## Cách làm bài

Mỗi lúc chỉ **một câu** được dựng trên cluster. Khi playground khởi động xong, Question 1 đã sẵn sàng.

1. Làm bài trong tab **cplane-01**. Từ đó có thể `ssh node-01`, `ssh node-02`, `ssh dev-machine`.
2. Chạy `cka check N` để chấm: lệnh in PASS/FAIL từng tiêu chí. Câu đạt được đánh dấu ✅ ngay.
3. Chuyển câu bằng ô nhập ở cuối mỗi câu:
   - `NEXT`: chấm câu hiện tại, **dọn sạch môi trường** của câu đó, rồi dựng câu tiếp theo.
   - `SKIP`: bỏ qua không chấm, dọn môi trường rồi dựng câu tiếp theo.

Lệnh hỗ trợ trên `cplane-01`:

```bash
cka status      # câu đang dựng + các câu đã PASS
cka question 5  # đề đầy đủ câu 5
cka check 5     # chấm câu 5
cka solution 5  # lời giải câu 5
cka goto 5      # dọn câu hiện tại, dựng câu 5
```

::remark-box
---
kind: warning
---
- Khi chuyển câu, mọi thứ bạn tạo cho câu cũ đều bị xóa. Hãy chấm trước khi chuyển.
- **Question 11** gỡ CNI của cluster; trong lúc làm câu này Pod mới không có mạng.
- **Question 14** làm hỏng kube-apiserver; `kubectl` không dùng được cho tới khi bạn sửa xong.
::

## Question 1: ArgoCD với Helm

Thêm Helm repo của Argo CD dưới tên `argocd`, rồi render (template) chart **7.7.3** với release `argocd` cho namespace `argocd`, không kèm CRD. Lưu manifest vào `/root/argo-helm.yaml`.

Đề đầy đủ: chạy `cka question 1` trên `cplane-01`. Video: [https://youtu.be/8GzJ-x9ffE0](https://youtu.be/8GzJ-x9ffE0)

::simple-task
---
:tasks: tasks
:name: verify_q1
---
#active
Chưa chấm. Chạy `cka check 1` hoặc nhập `NEXT` bên dưới.

#completed
Question 1 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q1
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 1 sẽ bị dọn sạch, sau đó Question 2 được dựng.

#completed
Đã dọn Question 1. Question 2 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 1
---
Chạy `cka solution 1` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 2: Sidecar

Thêm container `sidecar` (image `busybox:stable`) vào Deployment `wordpress`. Sidecar đọc file `wordpress.log` qua một volume dùng chung gắn ở `/var/log`.

Đề đầy đủ: chạy `cka question 2` trên `cplane-01`. Video: [https://youtu.be/2diUcaV5TXw](https://youtu.be/2diUcaV5TXw)

::simple-task
---
:tasks: tasks
:name: verify_q2
---
#active
Chưa chấm. Chạy `cka check 2` hoặc nhập `NEXT` bên dưới.

#completed
Question 2 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q2
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 2 sẽ bị dọn sạch, sau đó Question 3 được dựng.

#completed
Đã dọn Question 2. Question 3 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 2
---
Chạy `cka solution 2` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 3: Gateway API

Chuyển Ingress `web` (namespace `web-app`) sang Gateway API: tạo Gateway `web-gateway` và HTTPRoute `web-route` cho host `gateway.web.k8s.local`, giữ nguyên TLS và luật định tuyến.

Đề đầy đủ: chạy `cka question 3` trên `cplane-01`. Video: [https://youtu.be/W-Rt_U8any4](https://youtu.be/W-Rt_U8any4)

::simple-task
---
:tasks: tasks
:name: verify_q3
---
#active
Chưa chấm. Chạy `cka check 3` hoặc nhập `NEXT` bên dưới.

#completed
Question 3 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q3
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 3 sẽ bị dọn sạch, sau đó Question 4 được dựng.

#completed
Đã dọn Question 3. Question 4 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 3
---
Chạy `cka solution 3` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 4: Resources

Hạ Deployment `wordpress` về **0** replica, đặt requests/limits chia đều tài nguyên node cho **3** Pod (init container và container chính giống hệt nhau), rồi tăng lại **3** replica.

Đề đầy đủ: chạy `cka question 4` trên `cplane-01`. Video: [https://youtu.be/Hkl9XgMKxic](https://youtu.be/Hkl9XgMKxic)

::simple-task
---
:tasks: tasks
:name: verify_q4
---
#active
Chưa chấm. Chạy `cka check 4` hoặc nhập `NEXT` bên dưới.

#completed
Question 4 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q4
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 4 sẽ bị dọn sạch, sau đó Question 5 được dựng.

#completed
Đã dọn Question 4. Question 5 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 4
---
Chạy `cka solution 4` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 5: StorageClass

Tạo StorageClass `local-storage` (provisioner `rancher.io/local-path`, binding chờ consumer), sau đó biến nó thành StorageClass mặc định **duy nhất**. Không sửa Deployment hay PVC có sẵn.

Đề đầy đủ: chạy `cka question 5` trên `cplane-01`. Video: [https://youtu.be/WmbIrlbqjPw](https://youtu.be/WmbIrlbqjPw)

::simple-task
---
:tasks: tasks
:name: verify_q5
---
#active
Chưa chấm. Chạy `cka check 5` hoặc nhập `NEXT` bên dưới.

#completed
Question 5 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q5
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 5 sẽ bị dọn sạch, sau đó Question 6 được dựng.

#completed
Đã dọn Question 5. Question 6 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 5
---
Chạy `cka solution 5` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 6: PriorityClass

Tạo PriorityClass `high-priority` có value nhỏ hơn đúng **1** so với PriorityClass do người dùng tạo có value lớn nhất, rồi cho Deployment `busybox-logger` (namespace `priority`) dùng nó.

Đề đầy đủ: chạy `cka question 6` trên `cplane-01`. Video: [https://youtu.be/wiL_M9qbPX4](https://youtu.be/wiL_M9qbPX4)

::simple-task
---
:tasks: tasks
:name: verify_q6
---
#active
Chưa chấm. Chạy `cka check 6` hoặc nhập `NEXT` bên dưới.

#completed
Question 6 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q6
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 6 sẽ bị dọn sạch, sau đó Question 7 được dựng.

#completed
Đã dọn Question 6. Question 7 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 6
---
Chạy `cka solution 6` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 7: Ingress

Expose Deployment trong namespace `echo-sound` bằng Service NodePort `echo-service` cổng **8080**, rồi tạo Ingress `echo` cho `http://example.org/echo`.

Đề đầy đủ: chạy `cka question 7` trên `cplane-01`. Video: [https://youtu.be/mtORnV8AlI4](https://youtu.be/mtORnV8AlI4)

::simple-task
---
:tasks: tasks
:name: verify_q7
---
#active
Chưa chấm. Chạy `cka check 7` hoặc nhập `NEXT` bên dưới.

#completed
Question 7 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q7
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 7 sẽ bị dọn sạch, sau đó Question 8 được dựng.

#completed
Đã dọn Question 7. Question 8 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 7
---
Chạy `cka solution 7` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 8: CRDs

Ghi danh sách CRD của cert-manager vào `/root/resources.yaml`, và tài liệu của trường `spec.subject` trong resource Certificate vào `/root/subject.yaml`.

Đề đầy đủ: chạy `cka question 8` trên `cplane-01`. Video: [https://youtu.be/mKvkcjoYzOc](https://youtu.be/mKvkcjoYzOc)

::simple-task
---
:tasks: tasks
:name: verify_q8
---
#active
Chưa chấm. Chạy `cka check 8` hoặc nhập `NEXT` bên dưới.

#completed
Question 8 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q8
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 8 sẽ bị dọn sạch, sau đó Question 9 được dựng.

#completed
Đã dọn Question 8. Question 9 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 8
---
Chạy `cka solution 8` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 9: NetworkPolicy

Trong `/root/network-policies` có vài NetworkPolicy. Chọn và apply policy cho phép frontend nói chuyện với backend mà ít quyền nhất.

Đề đầy đủ: chạy `cka question 9` trên `cplane-01`. Video: [https://youtu.be/EIjpWA0AGG4](https://youtu.be/EIjpWA0AGG4)

::simple-task
---
:tasks: tasks
:name: verify_q9
---
#active
Chưa chấm. Chạy `cka check 9` hoặc nhập `NEXT` bên dưới.

#completed
Question 9 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q9
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 9 sẽ bị dọn sạch, sau đó Question 10 được dựng.

#completed
Đã dọn Question 9. Question 10 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 9
---
Chạy `cka solution 9` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 10: HPA

Tạo HPA `apache-server` trong namespace `autoscale` cho Deployment `apache-deployment`: CPU mục tiêu **50%**, từ **1** tới **4** Pod, cửa sổ ổn định khi scale down **30** giây.

Đề đầy đủ: chạy `cka question 10` trên `cplane-01`. Video: [https://youtu.be/X0ISIy9Bd7U](https://youtu.be/X0ISIy9Bd7U)

::simple-task
---
:tasks: tasks
:name: verify_q10
---
#active
Chưa chấm. Chạy `cka check 10` hoặc nhập `NEXT` bên dưới.

#completed
Question 10 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q10
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 10 sẽ bị dọn sạch, sau đó Question 11 được dựng.

#completed
Đã dọn Question 10. Question 11 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 10
---
Chạy `cka solution 10` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 11: CNI

Cluster đang không có CNI. Cài một CNI từ manifest (Calico v3.28.2 qua `tigera-operator`, hoặc Flannel v0.26.1) sao cho Pod liên lạc được với nhau và hỗ trợ NetworkPolicy.

> Trên playground này cluster dùng flannel; lab sẽ gỡ flannel trước khi dựng câu. Khi chuyển câu, flannel được cài lại.

Đề đầy đủ: chạy `cka question 11` trên `cplane-01`. Video: [https://youtu.be/SV3V5VwR2sk](https://youtu.be/SV3V5VwR2sk)

::simple-task
---
:tasks: tasks
:name: verify_q11
---
#active
Chưa chấm. Chạy `cka check 11` hoặc nhập `NEXT` bên dưới.

#completed
Question 11 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q11
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 11 sẽ bị dọn sạch, sau đó Question 12 được dựng.

#completed
Đã dọn Question 11. Question 12 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 11
---
Chạy `cka solution 11` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 12: PV / PVC

Deployment MariaDB trong namespace `mariadb` bị xóa. Tạo PVC `mariadb` (`ReadWriteOnce`, **250Mi**) dùng lại PV có sẵn, sửa `~/mariadb-deploy.yaml` cho dùng PVC đó rồi apply.

Đề đầy đủ: chạy `cka question 12` trên `cplane-01`. Video: [https://youtu.be/0h2Dik_OTvw](https://youtu.be/0h2Dik_OTvw)

::simple-task
---
:tasks: tasks
:name: verify_q12
---
#active
Chưa chấm. Chạy `cka check 12` hoặc nhập `NEXT` bên dưới.

#completed
Question 12 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q12
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 12 sẽ bị dọn sạch, sau đó Question 13 được dựng.

#completed
Đã dọn Question 12. Question 13 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 12
---
Chạy `cka solution 12` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 13: cri-dockerd

Cài gói `cri-dockerd.deb` bằng `dpkg`, bật và chạy service `cri-docker`, đặt bốn tham số sysctl mà đề yêu cầu.

> Làm trên máy `dev-machine` (`ssh dev-machine`); gói nằm ở `/root/cri-dockerd.deb` trên máy đó.

Đề đầy đủ: chạy `cka question 13` trên `cplane-01`. Video: [https://youtu.be/u3kUI9lFPWE](https://youtu.be/u3kUI9lFPWE)

::simple-task
---
:tasks: tasks
:name: verify_q13
---
#active
Chưa chấm. Chạy `cka check 13` hoặc nhập `NEXT` bên dưới.

#completed
Question 13 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q13
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 13 sẽ bị dọn sạch, sau đó Question 14 được dựng.

#completed
Đã dọn Question 13. Question 14 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 13
---
Chạy `cka solution 13` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 14: kube-apiserver

kube-apiserver trên control plane không lên được sau một lần chuyển etcd. Tìm lỗi cấu hình và sửa để cluster hoạt động lại.

Đề đầy đủ: chạy `cka question 14` trên `cplane-01`. Video: [https://youtu.be/p1vNc1GacpI](https://youtu.be/p1vNc1GacpI)

::simple-task
---
:tasks: tasks
:name: verify_q14
---
#active
Chưa chấm. Chạy `cka check 14` hoặc nhập `NEXT` bên dưới.

#completed
Question 14 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q14
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 14 sẽ bị dọn sạch, sau đó Question 15 được dựng.

#completed
Đã dọn Question 14. Question 15 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 14
---
Chạy `cka solution 14` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 15: Taints & Tolerations

Taint một worker với `PERMISSION=granted:NoSchedule`, rồi chạy một Pod có toleration phù hợp trên chính worker đó.

> Worker được dùng là `node-01` (đề gốc gọi là `node01`).

Đề đầy đủ: chạy `cka question 15` trên `cplane-01`. Video: [https://youtu.be/-rs3AoAVyXE](https://youtu.be/-rs3AoAVyXE)

::simple-task
---
:tasks: tasks
:name: verify_q15
---
#active
Chưa chấm. Chạy `cka check 15` hoặc nhập `NEXT` bên dưới.

#completed
Question 15 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q15
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 15 sẽ bị dọn sạch, sau đó Question 16 được dựng.

#completed
Đã dọn Question 15. Question 16 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 15
---
Chạy `cka solution 15` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 16: NodePort

Cho Deployment `nodeport-deployment` (namespace `relative`) khai báo cổng **80** tên `http`, rồi tạo Service `nodeport-service` kiểu NodePort cổng **80**, nodePort **30080**.

Đề đầy đủ: chạy `cka question 16` trên `cplane-01`. Video: [https://youtu.be/t1FxX3PmYDQ](https://youtu.be/t1FxX3PmYDQ)

::simple-task
---
:tasks: tasks
:name: verify_q16
---
#active
Chưa chấm. Chạy `cka check 16` hoặc nhập `NEXT` bên dưới.

#completed
Question 16 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q16
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 16 sẽ bị dọn sạch, sau đó Question 17 được dựng.

#completed
Đã dọn Question 16. Question 17 đã sẵn sàng, kéo xuống để làm tiếp.
::

::hint-box
---
:summary: Lời giải Question 16
---
Chạy `cka solution 16` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::

## Question 17: TLS

Sửa ConfigMap của nginx trong namespace `nginx-static` để chỉ còn **TLSv1.3**, thêm IP của Service `nginx-service` vào `/etc/hosts` với tên `ckaquestion.k8s.local`, rồi kiểm tra bằng curl.

Đề đầy đủ: chạy `cka question 17` trên `cplane-01`. Video: [https://youtu.be/-6QTAhprvTo](https://youtu.be/-6QTAhprvTo)

::simple-task
---
:tasks: tasks
:name: verify_q17
---
#active
Chưa chấm. Chạy `cka check 17` hoặc nhập `NEXT` bên dưới.

#completed
Question 17 đạt! ✅
::

::user-input-task
---
:tasks: tasks
:name: next_q17
:validateRegex: ^[ ]*([Nn][Ee][Xx][Tt]|[Ss][Kk][Ii][Pp])[ ]*$
---
#active
Nhập `NEXT` (chấm rồi chuyển câu) hoặc `SKIP` (bỏ qua). Môi trường của Question 17 sẽ bị dọn sạch, sau đó bài thi kết thúc.

#completed
Đã dọn Question 17. Bạn đã làm hết 17 câu.
::

::hint-box
---
:summary: Lời giải Question 17
---
Chạy `cka solution 17` trên `cplane-01` để xem lời giải (kèm ghi chú cho môi trường này).
::
