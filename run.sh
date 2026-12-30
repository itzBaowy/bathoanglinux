#!/bin/bash
set -euo pipefail
umask 077
if (( EUID == 0 )); then echo 'Không chạy Chrome bằng root.' >&2; exit 1; fi
export DISPLAY=:88 LANG=C.UTF-8 XAUTHORITY="$HOME/.Xauthority"
password="$CREDENTIALS_DIRECTORY/vnc"
test -s "$password" || { echo 'Thiếu mật khẩu VNC.' >&2; exit 1; }
mkdir -p "$HOME/profile"
exec 9>"$HOME/session.lock"
flock -n 9 || { echo 'Phiên đang chạy.' >&2; exit 1; }
if [[ ! -e "$HOME/profile/Default/Preferences" ]]; then
    mkdir -p "$HOME/profile/Default"
    echo '{"translate":{"enabled":false},"intl":{"accept_languages":"vi,en-US,en"}}' > "$HOME/profile/Default/Preferences"
fi
touch "$XAUTHORITY"
printf 'add %s . %s\n' "$DISPLAY" "$(mcookie)" | xauth -q
display_pid='' browser_pid=''
cleanup() {
    trap - EXIT TERM INT
    for pid in "$browser_pid" "$display_pid"; do
        if [[ -n "$pid" ]]; then
            kill -TERM "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
        fi
    done
}
trap cleanup EXIT
trap 'exit 0' TERM INT

Xtigervnc "$DISPLAY" -geometry 800x600 -depth 24 -auth "$XAUTHORITY" \
    -nolisten tcp -localhost yes -rfbport 5908 -SecurityTypes VncAuth \
    -PasswordFile "$password" -MaxDisconnectionTime 0 -noreset \
    -FrameRate 10 -fakescreenfps 10 &
display_pid=$!
for ((i=0;i<100;i++)); do
    kill -0 "$display_pid"
    if [[ -S /tmp/.X11-unix/X88 ]]; then break; fi
    sleep 0.1
done
[[ -S /tmp/.X11-unix/X88 ]] || { echo 'Màn hình ảo chưa sẵn sàng.' >&2; exit 1; }

# One CPU for software rendering, leave the other available for the VPS.
cpu=$(awk '/^Cpus_allowed_list:/ {split($2,c,/[-,]/); print c[1]}' /proc/self/status)
taskset -c "$cpu" /usr/bin/google-chrome-stable \
    --user-data-dir="$HOME/profile" --no-first-run --no-default-browser-check \
    --disable-background-mode --disable-extensions --disable-sync --mute-audio \
    --disable-features=Translate --disable-session-crashed-bubble --lang=vi \
    --disk-cache-size=100663296 --disable-gpu-rasterization \
    --use-gl=angle --use-angle=swiftshader --window-position=0,0 --window-size=800,600 \
    --app=https://bathoangluc.online/play/ &
browser_pid=$!
wait -n "$browser_pid" "$display_pid"
