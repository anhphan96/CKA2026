---
kind: tutorial

title: 'CKA 2026 - 17 hands-on labs (Kubernetes 1.37)'

description: |
  17 bài thực hành CKA theo playlist CKA-PREP, mỗi lần một câu, có chấm điểm
  tự động và dọn sạch môi trường khi chuyển câu.

categories:
  - kubernetes

tagz:
  - cka
  - kubeadm
  - certification

createdAt: 2026-12-26
updatedAt: 2026-12-26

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
      # cka only runs on cplane-01: tell that instead of "command not found"
      echo '#!/bin/sh' > /usr/local/bin/cka
      echo 'echo "cka runs on cplane-01: open the cplane-01 tab (or exit this ssh session) and run: cka $*"; exit 1' >> /usr/local/bin/cka
      chmod 755 /usr/local/bin/cka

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
      rm -rf /root/CKA2026
      git clone --depth 1 https://github.com/anhphan96/CKA2026.git /root/CKA2026
      chmod +x /root/CKA2026/scripts/* /root/CKA2026/overlay/*/*.bash
      /root/CKA2026/scripts/cka question 1 >/dev/null   # clones the upstream labs
      ln -sf /root/CKA2026/scripts/cka /usr/local/bin/cka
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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 1 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 1 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "1" ] && [ "$IN" = "NEXT" ]; then
        cka check 1 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 1 -lt 17 ]; then cka goto $((1 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 2 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 2 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "2" ] && [ "$IN" = "NEXT" ]; then
        cka check 2 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 2 -lt 17 ]; then cka goto $((2 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 3 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 3 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "3" ] && [ "$IN" = "NEXT" ]; then
        cka check 3 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 3 -lt 17 ]; then cka goto $((3 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 4 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 4 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "4" ] && [ "$IN" = "NEXT" ]; then
        cka check 4 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 4 -lt 17 ]; then cka goto $((4 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 5 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 5 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "5" ] && [ "$IN" = "NEXT" ]; then
        cka check 5 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 5 -lt 17 ]; then cka goto $((5 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 6 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 6 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "6" ] && [ "$IN" = "NEXT" ]; then
        cka check 6 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 6 -lt 17 ]; then cka goto $((6 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 7 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 7 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "7" ] && [ "$IN" = "NEXT" ]; then
        cka check 7 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 7 -lt 17 ]; then cka goto $((7 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 8 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 8 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "8" ] && [ "$IN" = "NEXT" ]; then
        cka check 8 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 8 -lt 17 ]; then cka goto $((8 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 9 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 9 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "9" ] && [ "$IN" = "NEXT" ]; then
        cka check 9 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 9 -lt 17 ]; then cka goto $((9 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 10 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 10 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "10" ] && [ "$IN" = "NEXT" ]; then
        cka check 10 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 10 -lt 17 ]; then cka goto $((10 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 11 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 11 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "11" ] && [ "$IN" = "NEXT" ]; then
        cka check 11 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 11 -lt 17 ]; then cka goto $((11 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 12 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 12 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "12" ] && [ "$IN" = "NEXT" ]; then
        cka check 12 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 12 -lt 17 ]; then cka goto $((12 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 13 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 13 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "13" ] && [ "$IN" = "NEXT" ]; then
        cka check 13 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 13 -lt 17 ]; then cka goto $((13 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 14 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 14 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "14" ] && [ "$IN" = "NEXT" ]; then
        cka check 14 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 14 -lt 17 ]; then cka goto $((14 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 15 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 15 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "15" ] && [ "$IN" = "NEXT" ]; then
        cka check 15 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 15 -lt 17 ]; then cka goto $((15 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 16 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 16 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "16" ] && [ "$IN" = "NEXT" ]; then
        cka check 16 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 16 -lt 17 ]; then cka goto $((16 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi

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
      CUR=$(cat /root/.cka-prep/current 2>/dev/null || true)
      case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
      # the examiner runs this task again and again until it succeeds
      IN=$(echo "x(.input)" | tr -d ' ' | tr a-z A-Z)
      case "$IN" in
        NEXT|SKIP) ;;
        *)
          # a later question was started (SKIP/NEXT further down the page): this one counts as skipped
          if [ "$CUR" -gt 17 ]; then echo "Skipped: the session is on Question $CUR"; exit 0; fi
          echo "Waiting for NEXT or SKIP"; exit 1 ;;
      esac
      if [ "$CUR" -gt 17 ]; then
        echo "The session is already on Question $CUR - nothing to do."
        exit 0
      fi
      if [ "$CUR" = "17" ] && [ "$IN" = "NEXT" ]; then
        cka check 17 >/dev/null 2>&1 || true
      fi
      # clean the question that is set up now (this one or an earlier one) and set up the next one
      if [ 17 -lt 17 ]; then cka goto $((17 + 1)); elif [ "$CUR" -gt 0 ]; then cka cleanup "$CUR"; fi
---

Bộ 17 bài thực hành CKA. Đề, lab setup và video thuộc về [CameronMetcalfe22/CKA-PREP](https://github.com/CameronMetcalfe22/CKA-PREP), dùng với sự đồng ý của tác giả. Phần chấm điểm, dọn môi trường và điều chỉnh cho playground nằm ở [github.com/anhphan96/CKA2026](https://github.com/anhphan96/CKA2026).

Đề giữ nguyên văn tiếng Anh như repo gốc. Có thể in lại trong terminal bằng `cka question N`.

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
- **Question 14** làm hỏng kube-apiserver; `kubectl` không dùng được cho tới khi bạn sửa xong.
::

## Question 1: ArgoCD

**Task**

Install Argo CD in a kubernetes cluster using helm while ensuring the CRDs are not installed (as they are pre installed)

1. Add the official Argo CD Helm repository with the name `argocd` (`https://argoproj.github.io/argo-helm`)

2. Generate a Helm template using the release name `argocd` from the Argo CD chart version `7.7.3` for the `argocd` namespace

3. Ensure that CRDs are not installed by configuring the chart accordingly

4. Save the generated YAML manifest to `/root/argo-helm.yaml`

Video: [https://youtu.be/8GzJ-x9ffE0](https://youtu.be/8GzJ-x9ffE0)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
helm repo list | grep argocd                         # repo argocd -> https://argoproj.github.io/argo-helm
grep -c 'kind: CustomResourceDefinition' /root/argo-helm.yaml   # 0 = no CRDs rendered
grep -m1 'helm.sh/chart: argo-cd-7.7.3' /root/argo-helm.yaml    # chart version 7.7.3
grep -m1 'namespace: argocd' /root/argo-helm.yaml             # rendered for namespace argocd
```
::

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

**Task**

Update the existing `wordpress` deployment adding a sidecar container named `sidecar` using the `busybox:stable` image to the existing pod

The new sidecar container has to run the following command

```bash
/bin/sh -c tail -f /var/log/wordpress.log
```

Use a volume mounted at `/var/log` to make the log file `wordpress.log` available to the co-located container

Video: [https://youtu.be/2diUcaV5TXw](https://youtu.be/2diUcaV5TXw)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get deploy wordpress -o jsonpath='{.spec.template.spec.containers[*].name}'; echo   # wordpress sidecar
kubectl get deploy wordpress -o yaml | grep -B2 -A3 'mountPath: /var/log'                     # both containers mount it
kubectl rollout status deploy wordpress
kubectl logs deploy/wordpress -c sidecar --tail=5          # the sidecar prints the wordpress.log lines
```
::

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

You have an existing web application deployed in a Kubernetes cluster using an Ingress resource named `web`.

You must migrate the existing Ingress configuration to the new Kubernetes Gateway API, maintaining the existing HTTPS access configuration

**Task**

1. Create a Gateway Resource named `web-gateway` with hostname `gateway.web.k8s.local` that maintains the exisiting TLS and listener configuration from the existing Ingress resource named `web`

2. Create a HTTPRoute resource named `web-route` with hostname `gateway.web.k8s.local` that maintains the existing routing rules from the current Ingress resource named `web`.

Note: A GatewayClass named `nginx-class` is already installed in the cluster

Video: [https://youtu.be/W-Rt_U8any4](https://youtu.be/W-Rt_U8any4)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl -n web-app get gateway,httproute
kubectl -n web-app get gateway web-gateway -o yaml | grep -A12 'listeners:'   # HTTPS 443, hostname, certificateRefs web-tls
kubectl -n web-app get httproute web-route -o yaml | grep -A12 'spec:'       # parentRefs web-gateway, hostname, backendRefs web-service:80
kubectl -n web-app get ingress web -o yaml | grep -A10 'rules:'              # compare: same host, path and backend
```
::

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

## Question 4: Pod Resources

You are managing a WordPress application running in a Kubernetes cluster

Your task is to adjust the Pod resource requests and limits to ensure stable operation

**Task**

1. Scale down the `wordpress` deployment to 0 replicas

2. Edit the deployment and divide the node resource evenly across all 3 pods

3. Assign fair and equal CPU and memory to each Pod

4. Add sufficient overhead to avoid node instability

Ensure both the init containers and the main containers use exactly the same resource requests and limits

After making the changes scale the deployment back to 3 replicas

Video: [https://youtu.be/Hkl9XgMKxic](https://youtu.be/Hkl9XgMKxic)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get deploy wordpress                    # READY 3/3
kubectl get deploy wordpress -o jsonpath='{range .spec.template.spec.initContainers[*]}{.name}: {.resources}{"\n"}{end}{range .spec.template.spec.containers[*]}{.name}: {.resources}{"\n"}{end}'
kubectl get pods -l app=wordpress -o wide        # 3 Pods Running, none Pending
kubectl describe node node-01 | grep -A8 'Allocated resources'
```
::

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

**Task**

1. Create a new StorageClass named `local-storage` with the provisioner `rancher.io/local-path`. Set the VolumeBindingMode to `WaitForFirstCustomer`. Do not make the SC default

2. Patch the StorageClass to make it the default StorageClass

3. Ensure `local-storage` is the only default class

Do not modify any existing Deployments or PersistentVolumeClaims

Video: [https://youtu.be/WmbIrlbqjPw](https://youtu.be/WmbIrlbqjPw)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get sc                                   # only local-storage shows (default)
kubectl get sc local-storage -o jsonpath='{.provisioner} {.volumeBindingMode}'; echo   # rancher.io/local-path WaitForFirstConsumer
```
::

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

You're working in a kubernetes cluster with an existing deployment named `busybox-logger` running in the `priority` namespace.

The cluster already has at least one user defined Priority Class

**Task**

1. Create a new Priority Class named `high-priority` for user workloads. The value of this class should be exactly one less than the highest existing user-defined priority class

2. Patch the existing deployment `busybox-logger` in the `priority` namespace to use the newly created `high-priority` class

Video: [https://youtu.be/wiL_M9qbPX4](https://youtu.be/wiL_M9qbPX4)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get priorityclass                        # high-priority = highest user-defined value - 1
kubectl -n priority get deploy busybox-logger -o jsonpath='{.spec.template.spec.priorityClassName}'; echo
kubectl -n priority get pods -o custom-columns=NAME:.metadata.name,PRIORITY:.spec.priority,STATUS:.status.phase
```
::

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

**Task**

1. Expose the existing deployment with a service called `echo-service` using Service Port 8080 type=`NodePort`

2. Create a new ingress resource named `echo` in the `echo-sound` namespace for `http://example.org/echo`

3. The availability of the Service `echo-service` can be checked using the following command

```bash
curl NODEIP:NODEPORT/echo
```

In the exam it may give you a command like curl -o /dev/null -s -w "%{http_code}\n" `http://example.org/echo`

This requires an ingress controller, to get this to work ensure your `/etc/hosts` file has an entry for your NodeIP pointing to `example.org`

Video: [https://youtu.be/mtORnV8AlI4](https://youtu.be/mtORnV8AlI4)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl -n echo-sound get svc echo-service       # TYPE NodePort, PORT 8080:3xxxx
kubectl -n echo-sound get ingress echo -o yaml | grep -A10 'rules:'   # host example.org, path /echo
NODEIP=$(kubectl get node node-01 -o jsonpath='{.status.addresses[0].address}')
NP=$(kubectl -n echo-sound get svc echo-service -o jsonpath='{.spec.ports[0].nodePort}')
curl -s http://$NODEIP:$NP/echo | head -5        # the echo server answers
```
::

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

**Task**

1. Create a list of all `cert-manager` [CRDs] and save it to `/root/resources.yaml`

2. Using kubectl extract the documentation for the subject specification field of the Certifciate Custom Resource and save it to `/root/subject.yaml`

You may use any output format that kubectl supports

Video: [https://youtu.be/mKvkcjoYzOc](https://youtu.be/mKvkcjoYzOc)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
cat /root/resources.yaml                         # only cert-manager CRDs
grep -c cert-manager /root/resources.yaml
grep -iE 'organizations|countries' /root/subject.yaml   # the spec.subject fields are documented
```
::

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

There are two deployments, Frontend and Backend

Frontend is in the `frontend` namespace, Backend is in the `backend` namespace

**Task**

Look at the Network Policy YAML files in `/root/network-policies`

Decide which of the policies provides the functionality to allow interaction between the `frontend` and the `backend` deployments in the least permissive way and deploy that yaml

Video: [https://youtu.be/EIjpWA0AGG4](https://youtu.be/EIjpWA0AGG4)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl -n backend get netpol
kubectl -n backend describe netpol               # only the least permissive policy is applied
BIP=$(kubectl -n backend get svc backend-service -o jsonpath='{.spec.clusterIP}')
kubectl -n frontend exec deploy/frontend-deployment -- curl -s -m 3 -o /dev/null -w '%{http_code}\n' http://$BIP   # 200
```
::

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

Create a new HorizontalPodAutoScaler(HPA) named `apache-server` in the `autoscale` namespace

**Task**

1. The HPA must target the existing deployment called `apache-deployment` in the `autoscale` namespace

2. Set the HPA to target for 50% CPU usage per Pod

3. Configure the HPA to have a minimum of 1 pod and a maximum of 4 pods

4. Set the downscale stabilization window to 30 seconds

Video: [https://youtu.be/X0ISIy9Bd7U](https://youtu.be/X0ISIy9Bd7U)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl -n autoscale get hpa apache-server        # TARGETS cpu: x%/50%, MINPODS 1, MAXPODS 4
kubectl -n autoscale get hpa apache-server -o yaml | grep -A4 -E 'scaleDown|scaleTargetRef'
```
::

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

Install and configure a CNI of your choice tht meets the specified requirements,

Choose one of the following:

Flannel (v0.26.1) using the manifest `kube-flannel.yml` (https://github.com/flannel-io/flannel/releases/download/v0.26.1/kube-flannel.yml) or

Calico (v3.28.2) using the manifest `tigera-operator.yaml` (https://raw.githubusercontent.com/projectcalico/calico/v3.28.2/manifests/tigera-operator.yaml)

The CNI you choose must

1. Let pods communicate with each other

2. Support network policy enforcement

3. Install from manifest

::remark-box
---
kind: info
---
Cluster vẫn giữ CNI hiện có (flannel) để các câu khác không bị ảnh hưởng. Bộ chấm kiểm tra bạn đã chọn Calico và cài `tigera-operator` từ manifest; không cần tạo `Installation`.
::

Video: [https://youtu.be/SV3V5VwR2sk](https://youtu.be/SV3V5VwR2sk)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get ns tigera-operator
kubectl -n tigera-operator get deploy tigera-operator    # READY 1/1
kubectl get crd installations.operator.tigera.io       # must exist: kubectl apply fails on this CRD (too long), use kubectl create -f
```
::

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

## Question 12: PersistentVolume

A user accidentally deleted the MariaDB Deployment in the `mariadb` namespace. The deployment was configured with persistent storage. Your responsibility is to re-establish the deployment while ensuring data is preserved by reusing the available PersistentVolume

**Task**

A PersistentVolume already exists and is retained for reuse. Only one PV exists

Create a Persistent Volume Claim (PVC) named `mariadb` in the `mariadb` namespace with the spec

Access Mode = `ReadWriteOnce`

Storage = `250Mi`

Edit the MariaDb Deployment file located at `~/mariadb-deploy.yaml` to use the PVC created in the previous step

Apply the updated Deployment file to the cluster

Ensure the MariaDB Deployment is running and Stable

Video: [https://youtu.be/0h2Dik_OTvw](https://youtu.be/0h2Dik_OTvw)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get pv                                    # still only mariadb-pv, STATUS Bound, CLAIM mariadb/mariadb
kubectl -n mariadb get pvc mariadb                # Bound, 250Mi, RWO
kubectl -n mariadb get deploy mariadb             # READY 1/1
kubectl -n mariadb get pods
```
::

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

**Task**

Set up cri-dockerd

Install the debian package `~/cri-dockerd.deb` using `dpkg`

Enable and start the `cri-docker` service

Configure these parameters:

1. Set `net.bridge.bridge-nf-call-iptables` to 1

2. Set `net.ipv6.conf.all.forwarding` to 1

3. Set `net.ipv4.ip_forward` to 1

4. Set `net.netfilter.nf_conntrack_max` to `131072`

::remark-box
---
kind: info
---
Làm bài trên máy `dev-machine` (`ssh dev-machine`); gói nằm ở `/root/cri-dockerd.deb` trên máy đó. Chấm bằng `cka check 13` trên `cplane-01`: bộ chấm tự ssh sang `dev-machine` để kiểm tra.
::

Video: [https://youtu.be/u3kUI9lFPWE](https://youtu.be/u3kUI9lFPWE)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
# on the machine where you installed it
dpkg -l | grep cri-dockerd
systemctl is-enabled cri-docker.service; systemctl is-active cri-docker.service   # enabled / active
sysctl net.bridge.bridge-nf-call-iptables net.ipv6.conf.all.forwarding net.ipv4.ip_forward net.netfilter.nf_conntrack_max
```
::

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

After a cluster migration, the controlplane `kube-apiserver` is not coming up

Before the migration, the etcd was external and in HA, after migration the kube-api server was pointing to etcd peer port `2380`

**Task**

Fix it

Video: [https://youtu.be/p1vNc1GacpI](https://youtu.be/p1vNc1GacpI)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl get nodes                                 # the API server answers again
kubectl -n kube-system get pod kube-apiserver-cplane-01    # Running
grep etcd-servers /etc/kubernetes/manifests/kube-apiserver.yaml   # https://127.0.0.1:2379
```
::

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

**Task**

1. Add a taint to `node01` so tht no normal pods can be scheduled in this node. `key=PERMISSION`, `value=granted`, `Type=NoSchedule`

2. Schedule a Pod on `node01` adding the correct toleration to the spec so it can be deployed

::remark-box
---
kind: info
---
Worker được dùng là `node-01` (đề gốc gọi là `node01`).
::

Video: [https://youtu.be/-rs3AoAVyXE](https://youtu.be/-rs3AoAVyXE)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl describe node node-01 | grep Taints      # PERMISSION=granted:NoSchedule
kubectl get pods -o wide                          # your Pod is Running on node-01
kubectl get pod <pod> -o jsonpath='{.spec.tolerations}'; echo
```
::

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

There is a deployment named `nodeport-deployment` in the `relative` namespace

**Task**

1. Configure the deployment so it can be exposed on port `80`, `name=http`, protocol TCP

2. Create a new Service named `nodeport-service` exposing the container port `80`, protocol TCP, Node Port `30080`

3. Configure the new Service to also expose the individual pods using NodePort

Video: [https://youtu.be/t1FxX3PmYDQ](https://youtu.be/t1FxX3PmYDQ)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl -n relative get deploy nodeport-deployment -o jsonpath='{.spec.template.spec.containers[0].ports}'; echo   # containerPort 80, name http
kubectl -n relative get svc nodeport-service      # NodePort 80:30080/TCP
kubectl -n relative get endpointslice -l kubernetes.io/service-name=nodeport-service
NODEIP=$(kubectl get node node-01 -o jsonpath='{.status.addresses[0].address}')
curl -s -o /dev/null -w '%{http_code}\n' http://$NODEIP:30080   # 200
```
::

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

There is an existing deployment in the `nginx-static` namespace. The deployment contains a ConfigMap that supports `TLSv1.2` and `TLSv1.3` as well as a Secret for TLS.

There is a service called `nginx-service` in the `nginx-static` namespace that is currently exposing the deployment.

**Task**

1. Configure the ConfigMap to only support `TLSv1.3`

2. Add the IP address of the service in `/etc/hosts` and name it `ckaquestion.k8s.local`

3. Verify everything is working using the following commands

```bash
curl -vk --tls-max 1.2 https://ckaquestion.k8s.local # should fail
curl -vk --tlsv1.3 https://ckaquestion.k8s.local # should work
```

Video: [https://youtu.be/-6QTAhprvTo](https://youtu.be/-6QTAhprvTo)

::hint-box
---
:summary: Tự kiểm tra như khi đi thi (không có lệnh chấm)
---
Trong phòng thi không có `cka check`: tự xác nhận bằng các lệnh này trước khi chuyển câu.

```bash
kubectl -n nginx-static get cm nginx-config -o yaml | grep ssl_protocols   # only TLSv1.3
grep ckaquestion.k8s.local /etc/hosts             # the ClusterIP of the Service
curl -vk --tls-max 1.2 https://ckaquestion.k8s.local 2>&1 | tail -3   # must fail
curl -vk --tlsv1.3 https://ckaquestion.k8s.local 2>&1 | grep -E 'SSL connection|HTTP/'   # TLSv1.3, 200
```
::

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
