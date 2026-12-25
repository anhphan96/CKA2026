# Tutorial trên iximiuz Labs

`tutorials/cka-prep/index.md` là tutorial chạy trên playground `k8s-omni`
(`cplane-01`, `node-01`, `node-02`, `dev-machine`).

Trang tutorial chỉ có phần tóm tắt từng câu và link video. Đề đầy đủ xem bằng `cka question N`.

## Đăng lần đầu

```bash
curl -sf https://labs.iximiuz.com/cli/install.sh | sh
export PATH=$PATH:$HOME/.iximiuz/labctl/bin
labctl auth login

git clone https://github.com/anhphan96/CKA-PREP-iximiuz.git ~/CKA-PREP-iximiuz
cd ~/CKA-PREP-iximiuz/iximiuz/tutorials/cka-prep
labctl content create tutorial cka-prep-k8s-1-37      # in ra tên có hậu tố, ví dụ cka-prep-k8s-1-37-xxxxxxxx
labctl content push tutorial <tên-vừa-in> --dir . --file index.md --force
```

## Cập nhật

```bash
cd ~/CKA-PREP-iximiuz && git pull
cd iximiuz/tutorials/cka-prep
labctl content push tutorial <tên> --dir . --file index.md --force
```
