#!/bin/bash
set -euo pipefail
umask 022
cd "$(dirname "$0")"
if (( EUID != 0 )); then echo 'Dùng sudo bash install-web.sh' >&2; exit 1; fi
# shellcheck source=/dev/null
. /etc/os-release
if [[ "$ID" != ubuntu || "$VERSION_ID" != 24.04 || ! -d /run/systemd/system ]]; then
    echo 'Cần Ubuntu 24.04 chạy systemd.' >&2
    exit 1
fi
if [[ ! -s /etc/bathoang/vnc || ! -f /etc/systemd/system/bathoang.service ]]; then
    echo 'Cài game bằng sudo bash install.sh trước.' >&2
    exit 1
fi

ip=${1:-}
if [[ -z "$ip" ]]; then read -rp 'IPv4 công khai của VPS (không ghi cổng): ' ip; fi
dropin=/etc/systemd/system/bhl-web.service.d/https-standard.conf
port=8443
if [[ -f "$dropin" || "${2:-}" == 443 ]]; then port=443; fi
echo "Cần TCP 80 để xác minh và gia hạn IP, TCP $port để xem game."
echo "Tên chứng chỉ IP sẽ được công khai. Xem điều khoản Let's Encrypt tại https://letsencrypt.org/repository/"
read -rp "Đồng ý điều khoản và tạo HTTPS cho $ip? [y/N] " answer
[[ "$answer" == y || "$answer" == Y ]] || exit 1

apt-get update
apt-get install -y --no-install-recommends python3-venv curl ca-certificates openssl
python3 - "$ip" <<'PY'
import ipaddress, socket, sys
try:
    ip = ipaddress.IPv4Address(sys.argv[1])
    if not ip.is_global or ip.is_multicast or ip.is_reserved:
        raise ValueError
except ValueError:
    sys.exit("Hãy nhập IPv4 công khai hợp lệ.")
with socket.socket() as s:
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        s.bind(("", 80))
    except OSError:
        sys.exit("Cổng 80 đang bận. Không thay đổi dịch vụ khác trên VPS.")
PY
if ! systemctl is-active --quiet bhl-web.service || [[ "$port" == 443 && ! -f "$dropin" ]]; then
    python3 -c 'import socket, sys; socket.socket().bind(("",int(sys.argv[1])))' "$port" || { echo "Cổng $port đang bận." >&2; exit 1; }
fi
base=/opt/bhl-web
install -d -m 755 "$base" "$base/novnc"
install -d -m 700 /etc/bathoang
python3 -m venv "$base/venv"
"$base/venv/bin/pip" install --no-cache-dir --only-binary=:all: -r web/requirements.txt
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl -fsSL --retry 2 https://codeload.github.com/novnc/noVNC/tar.gz/refs/tags/v1.7.0 -o "$tmp"
echo "b1003a11b6e6e8d8f7f5e5586daae7f8ca651d8aee0aa155ff9ac841c48f52c6  $tmp" | sha256sum -c -
tar -xzf "$tmp" --no-same-owner --strip-components=1 -C "$base/novnc"
install -m 644 web/server.py web/login.html web/viewer.html "$base/"
install -m 755 web/cert "$base/"
"$base/cert" issue "$ip"
openssl x509 -in /etc/bathoang/fullchain.pem -checkip "$ip" -noout | grep -F 'does match' >/dev/null
echo "$ip" > /etc/bathoang/web-ip
if [[ ! -s /etc/bathoang/web-key ]]; then
    (umask 077; openssl rand -hex 16 > /etc/bathoang/web-key)
fi
install -m 755 bhl /usr/local/bin/bhl
install -m 644 web/bhl-web.service web/bhl-renew.service web/bhl-renew.timer /etc/systemd/system/
if [[ "$port" == 443 ]]; then install -D -m 644 web/https-standard.conf "$dropin"; fi
systemctl daemon-reload
systemctl enable --now bhl-renew.timer
systemctl enable bhl-web.service
systemctl restart bhl-web.service
curl --noproxy '*' -fsS --retry 5 --retry-connrefused --retry-delay 1 \
    --connect-to "$ip:$port:127.0.0.1:$port" "https://$ip:$port/" >/dev/null
/usr/local/bin/bhl web
