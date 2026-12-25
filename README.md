# CKA-PREP-iximiuz

Chấm điểm tự động, dọn môi trường và chế độ "mỗi lần một câu" cho bộ lab
[CameronMetcalfe22/CKA-PREP](https://github.com/CameronMetcalfe22/CKA-PREP) (17 câu, kèm playlist video).

Repo này **không chứa đề gốc**. Đề, lab setup và lời giải được clone từ repo gốc lúc chạy
(commit cố định trong `upstream.txt`). Ở đây chỉ có:

| Thư mục | Nội dung |
|---|---|
| `scripts/cka` | lệnh điều khiển phiên làm bài |
| `overlay/Question-N/validate.bash` | chấm điểm (repo gốc thiếu hoặc lỗi ở Q4, Q5, Q11, Q14) |
| `overlay/Question-N/cleanup.bash` | dọn sạch mọi thứ câu đó tạo ra |
| `overlay/Question-N/setup.bash` | thay setup gốc khi cần cho playground (Q3, Q5, Q10, Q11, Q13, Q14, Q17) |
| `overlay/Question-N/note.txt` | ghi chú khi đề gốc có lỗi đánh máy hoặc khác môi trường |
| `tests/auto-solve.sh` | lời giải mẫu để tự kiểm tra bộ lab |
| `iximiuz/` | tutorial cho [iximiuz Labs](https://labs.iximiuz.com) |

## Dùng trên một cluster kubeadm bất kỳ

Chạy với quyền root trên control plane (cần `git`, `kubectl`, `helm`):

```bash
git clone https://github.com/anhphan96/CKA-PREP-iximiuz.git ~/CKA-PREP-iximiuz
ln -sf ~/CKA-PREP-iximiuz/scripts/cka /usr/local/bin/cka

cka goto 1        # dựng câu 1 (lần đầu sẽ clone repo gốc vào /root/CKA-PREP)
cka question 1    # đọc đề
cka check 1       # chấm
cka next          # dọn câu 1, dựng câu 2
cka status        # câu đang dựng + các câu đã PASS
cka solution 1    # lời giải
```

Ghi chú môi trường:

- Q11 gỡ CNI flannel nếu cluster đang dùng flannel, và cài lại khi dọn. Với CNI khác, câu chỉ kiểm tra `tigera-operator`.
- Q13 làm trên `dev-machine` nếu ssh được, không thì trên worker đầu tiên.
- Q15 dùng worker đầu tiên (đề gốc gọi là `node01`).
- Q5 cài `local-path-provisioner` nếu cluster chưa có, và trả lại như cũ khi dọn.

## iximiuz Labs

Xem [iximiuz/README.md](iximiuz/README.md).

## Tự kiểm tra bộ lab

```bash
for N in $(seq 1 17); do
  cka goto $N; cka check $N && echo "Q$N: PASS trước khi giải (lỗi)"
  bash tests/auto-solve.sh $N; cka check $N || echo "Q$N: FAIL sau khi giải"
done
cka cleanup 17
```
