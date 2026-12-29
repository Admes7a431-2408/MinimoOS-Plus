#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
# Lanza una aplicación fuera del cgroup de minimo-shell (en app.slice, NI=0).
#   launch-app.sh <tag> <cmd> [args...]
set -u

if [ "$#" -lt 2 ]; then
    echo "uso: launch-app.sh <tag> <cmd> [args...]" >&2
    exit 2
fi

raw_tag=$1
shift

# Sanitiza <tag> a [a-zA-Z0-9_-] para el nombre de la unidad transitoria.
tag=$(printf '%s' "$raw_tag" | LC_ALL=C tr -cs 'a-zA-Z0-9_-' '-' | sed 's/^-*//;s/-*$//' | cut -c1-48)
[ -n "$tag" ] || tag=app

suffix=$(od -An -tx1 -N4 /dev/urandom 2>/dev/null | tr -d ' \n')
[ -n "$suffix" ] || suffix=$(date +%s)
rand="$$-${suffix}"

if command -v systemd-run >/dev/null 2>&1; then
    if systemd-run --user --collect --quiet --slice=app.slice -p ExitType=cgroup --unit="app-minimo-${tag}-${rand}" -- "$@"; then
        exit 0
    fi
fi

setsid -f "$@" </dev/null >/dev/null 2>&1
