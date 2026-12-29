#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Wrapper for mpvpaper: uses zero-overhead hwdec for matching aspect ratios,
# and a lightweight downscaled ambient-glass pillarbox/letterbox filter
# only when mode=="fit" and the video ratio differs >4% from the screen.
set -euo pipefail

SOCK="$1"
FIT_MODE="$2"
FIT_OPTS="$3"
SCREEN_W="${4:-1366}"
SCREEN_H="${5:-768}"
VIDEO="$6"

if [ -S "$SOCK" ]; then
    python3 -c '
import socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(0.5)
try:
    s.connect(sys.argv[1])
    s.sendall(b"{\"command\":[\"quit\"]}\n")
except OSError:
    pass
finally:
    s.close()
' "$SOCK" 2>/dev/null || true
    sleep 0.2
fi
TARGET_USER="${USER:-$(id -un)}"
pkill -u "$TARGET_USER" -f -- "input-ipc-server=$SOCK" 2>/dev/null || true
for _ in $(seq 1 15); do
    pgrep -u "$TARGET_USER" -f -- "input-ipc-server=$SOCK" >/dev/null 2>&1 || break
    sleep 0.1
done
if pgrep -u "$TARGET_USER" -f -- "input-ipc-server=$SOCK" >/dev/null 2>&1; then
    pkill -KILL -u "$TARGET_USER" -f -- "input-ipc-server=$SOCK" 2>/dev/null || true
    sleep 0.1
fi
WPE_PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/minimo-wpe.pid"
if [ ! -d "${XDG_RUNTIME_DIR:-}" ]; then
    WPE_PIDFILE="/tmp/minimo-wpe-$(id -u).pid"
fi
if [ -f "$WPE_PIDFILE" ]; then
    WPID="$(tr -d '[:space:]' < "$WPE_PIDFILE" 2>/dev/null || true)"
    if [[ "$WPID" =~ ^[0-9]+$ ]] && [ -r "/proc/$WPID/comm" ] && grep -q "linux-wallpaper" "/proc/$WPID/comm" 2>/dev/null; then
        kill -CONT "$WPID" 2>/dev/null || true
        kill -TERM "$WPID" 2>/dev/null || true
        for _ in $(seq 1 15); do
            kill -0 "$WPID" 2>/dev/null || break
            sleep 0.1
        done
        if kill -0 "$WPID" 2>/dev/null && [ -r "/proc/$WPID/comm" ] && grep -q "linux-wallpaper" "/proc/$WPID/comm" 2>/dev/null; then
            kill -KILL "$WPID" 2>/dev/null || true
            sleep 0.1
        fi
    fi
    rm -f "$WPE_PIDFILE"
fi
rm -f "$SOCK"

EXTRA_OPTS="hwdec=auto ${FIT_OPTS}"

VW=0
VH=0
if command -v ffprobe >/dev/null 2>&1; then
    DIMS="$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0:s=x "$VIDEO" 2>/dev/null || true)"
    if [[ "$DIMS" =~ ^([0-9]+)x([0-9]+)$ ]]; then
        VW="${BASH_REMATCH[1]}"
        VH="${BASH_REMATCH[2]}"
    fi
fi

# Optional 1080p VA-API decode cache for high-res (>1620p) videos:
# plays cached copy if ready; otherwise starts a low-priority background
# transcode and plays the original immediately on the first run.
if [ "$VH" -gt 1620 ] && command -v ffmpeg >/dev/null 2>&1 && [ -r /dev/dri/renderD128 ]; then
    CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/minimo-os/livewall"
    mkdir -p "$CACHE_DIR" 2>/dev/null || true
    META="$(stat -L -c '%Y|%s' "$VIDEO" 2>/dev/null || true)"
    if [ -n "$META" ]; then
        KEY="$(printf '%s|%s' "$VIDEO" "$META" | sha256sum | cut -c1-16)"
        CACHE_FILE="${CACHE_DIR}/${KEY}-1080.mp4"
        LOCK_FILE="${CACHE_DIR}/${KEY}.lock"
        if [ -s "$CACHE_FILE" ]; then
            VIDEO="$CACHE_FILE"
        elif command -v flock >/dev/null 2>&1; then
            TMP_FILE="${CACHE_DIR}/${KEY}-1080.tmp.mp4"
            nohup flock -n "$LOCK_FILE" sh -c '
src="$1"
dst="$2"
tmp="$3"
[ -s "$dst" ] && exit 0
trap "rm -f \"\$tmp\"" EXIT INT TERM
nice -n 19 ionice -c 3 ffmpeg -y -nostdin -hide_banner -loglevel error \
    -init_hw_device vaapi=va:/dev/dri/renderD128 -filter_hw_device va \
    -i "$src" -vf "format=nv12,hwupload,scale_vaapi=w=-2:h=1080" \
    -c:v h264_vaapi -qp 20 -an -movflags +faststart "$tmp" && \
    mv -f "$tmp" "$dst"
' _ "$VIDEO" "$CACHE_FILE" "$TMP_FILE" </dev/null >/dev/null 2>&1 &
        fi
    fi
fi

if [ "$FIT_MODE" = "fit" ] && [ "$VW" -gt 0 ] && [ "$VH" -gt 0 ] && [ "$SCREEN_W" -gt 0 ] && [ "$SCREEN_H" -gt 0 ]; then
    NEEDS_GLASS="$(python3 -c "
vr = $VW / $VH
sr = $SCREEN_W / $SCREEN_H
print('1' if abs(vr - sr) / sr > 0.04 else '0')
" 2>/dev/null || echo 0)"
    if [ "$NEEDS_GLASS" = "1" ]; then
        # Scale background directly down to 160x90 BEFORE blurring (~100x fewer pixels),
        # darken gently for contrast, upscale smoothly to screen size, and
        # composite crisp foreground scaled to fit inside screen bounds.
        FILTER="[vid1]split=2[bg][fg];[bg]scale=160:90:force_original_aspect_ratio=increase,crop=160:90,boxblur=8:2,eq=brightness=-0.16:saturation=1.18,scale=${SCREEN_W}:${SCREEN_H}:flags=bilinear[bgb];[fg]scale=${SCREEN_W}:${SCREEN_H}:force_original_aspect_ratio=decrease[fgc];[bgb][fgc]overlay=(W-w)/2:(H-h)/2[vo]"
        exec mpvpaper -o "no-audio loop-file=inf hwdec=auto-copy panscan=0 keepaspect=yes lavfi-complex='${FILTER}' input-ipc-server=${SOCK}" "*" "$VIDEO"
    fi
fi

exec mpvpaper -o "no-audio loop-file=inf ${EXTRA_OPTS} input-ipc-server=${SOCK}" "*" "$VIDEO"
