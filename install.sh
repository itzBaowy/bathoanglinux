#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if (( EUID != 0 )); then echo 'Dùng sudo bash install.sh' >&2; exit 1; fi
# shellcheck source=/dev/null
. /etc/os-release
if [[ "$ID" != ubuntu || "$VERSION_ID" != 24.04 || "$(dpkg --print-architecture)" != amd64 ]]; then
    echo 'Cần Ubuntu Server 24.04 x86_64.' >&2
    exit 1
fi
if [[ ! -d /run/systemd/system ]]; then echo 'Cần systemd đang chạy trên VPS.' >&2; exit 1; fi
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl gpg tigervnc-standalone-server \
    tigervnc-tools xauth util-linux fonts-liberation

if [[ ! -x /usr/bin/google-chrome-stable ]]; then
    # Use an isolated source list for this download. Chrome installs its own update source.
    tmp=$(mktemp -d)
    install -d -m 700 -o _apt "$tmp/pkg"
    trap 'rm -f "$tmp"/{chrome.list,google.asc,google.gpg} "$tmp"/pkg/google-chrome-stable_*.deb; rmdir "$tmp/pkg" "$tmp"' EXIT
    chmod 755 "$tmp"
    curl -fsSL https://dl.google.com/linux/linux_signing_key.pub -o "$tmp/google.asc"
    fp=$(gpg --batch --show-keys --with-colons "$tmp/google.asc" | awk -F: '$1=="fpr" && !seen++ {print $10}')
    [[ "$fp" == EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796 ]] || { echo 'Khóa Google đã thay đổi.' >&2; exit 1; }
    gpg --batch --dearmor -o "$tmp/google.gpg" "$tmp/google.asc"
    chmod 644 "$tmp/google.gpg"
    echo "deb [arch=amd64 signed-by=$tmp/google.gpg] https://dl.google.com/linux/chrome-stable/deb/ stable main" > "$tmp/chrome.list"
    chmod 644 "$tmp/chrome.list"
    opts=(-o "Dir::Etc::sourcelist=$tmp/chrome.list" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0)
    apt-get "${opts[@]}" update
    (cd "$tmp/pkg" && apt-get "${opts[@]}" download google-chrome-stable)
    apt-get install -y --no-install-recommends "$tmp"/pkg/google-chrome-stable_*.deb
fi

install -D -m 755 run.sh /usr/local/lib/bathoang/run.sh
install -D -m 755 bhl /usr/local/bin/bhl
install -m 644 bathoang.service /etc/systemd/system/bathoang.service
systemctl daemon-reload
if [[ ! -s /etc/bathoang/vnc ]]; then
    echo 'Đặt mật khẩu riêng cho VNC, tối đa 8 ký tự. Chọn n khi được hỏi view-only.'
    /usr/local/bin/bhl passwd
fi
systemctl enable bathoang.service
systemctl restart bathoang.service
sleep 4
systemctl is-active --quiet bathoang.service || { /usr/local/bin/bhl log; exit 1; }
echo 'Đã chạy. Trên Windows, mở SSH tunnel theo README rồi kết nối TigerVNC Viewer tới 127.0.0.1::5908.'
