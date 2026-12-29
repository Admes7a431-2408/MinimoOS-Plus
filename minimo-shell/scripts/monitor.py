#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Diego Ledesma (TRN1) — Minimo OS
"""Recolector persistente para MonitorWindow. Emite una línea JSON cada 2 s."""

import json
import os
import signal
import sys
import time
import psutil

INTERVAL = 2.0
VIRTUAL_PREFIXES = (
    "lo",
    "tailscale",
    "vpn",
    "tun",
    "tap",
    "wg",
    "docker",
    "veth",
    "br-",
    "virbr",
    "zt",
)

_running = True


def _stop(_sig, _frame):
    global _running
    _running = False


signal.signal(signal.SIGTERM, _stop)
signal.signal(signal.SIGINT, _stop)


def pick_physical_iface(net_stats, net_counters):
    """Elige la interfaz física activa ignorando VPNs y virtuales."""
    candidates = []
    for name in net_counters:
        if name.startswith(VIRTUAL_PREFIXES):
            continue
        is_physical = os.path.exists(f"/sys/class/net/{name}/device")
        if not is_physical:
            continue
        st = net_stats.get(name)
        is_up = bool(st and st.isup)
        counters = net_counters[name]
        traffic = counters.bytes_recv + counters.bytes_sent
        # Prioriza: activa (up) > mayor tráfico acumulado
        candidates.append((1 if is_up else 0, traffic, name))
    if not candidates:
        return None
    candidates.sort(reverse=True)
    return candidates[0][2]


def read_cpu_temp():
    """Lee la temperatura principal de CPU (coretemp > acpitz)."""
    try:
        temps = psutil.sensors_temperatures()
    except Exception:
        return None
    if not temps:
        return None
    for chip in ("coretemp", "k10temp", "zenpower", "acpitz"):
        entries = temps.get(chip)
        if not entries:
            continue
        for entry in entries:
            label = (entry.label or "").lower()
            if "package" in label or "tctl" in label or "tdie" in label:
                return int(round(entry.current))
        return int(round(entries[0].current))
    return None


def read_procs(n_cpu):
    """Lista de procesos de usuario/sistema relevantes (sin hilos del kernel sin RSS)."""
    procs = []
    for p in psutil.process_iter(["pid", "name", "cpu_percent", "memory_info", "username"]):
        try:
            info = p.info
            mi = info.get("memory_info")
            rss = int(mi.rss) if mi else 0
            cpu = info.get("cpu_percent") or 0.0
            if rss == 0 and cpu == 0.0:
                continue
            procs.append(
                {
                    "pid": info["pid"],
                    "name": info.get("name") or "",
                    # Normaliza respecto a los hilos totales (0-100 % del sistema)
                    "cpu": round(cpu / n_cpu, 1) if n_cpu > 0 else round(cpu, 1),
                    "mem": rss,
                    "user": info.get("username") or "",
                }
            )
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            continue
    return procs


def main():
    n_cpu = psutil.cpu_count(logical=True) or 1

    # Cebado inicial para que el primer cálculo de CPU/red tenga delta real
    psutil.cpu_percent(interval=None, percpu=True)
    for p in psutil.process_iter(["pid"]):
        try:
            p.cpu_percent(interval=None)
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            continue

    prev_net = psutil.net_io_counters(pernic=True)
    prev_t = time.monotonic()

    first_sleep = 0.25
    while _running:
        time.sleep(first_sleep)
        first_sleep = INTERVAL
        if not _running:
            break

        now = time.monotonic()
        dt = max(now - prev_t, 0.001)
        prev_t = now

        # CPU
        cores_raw = psutil.cpu_percent(interval=None, percpu=True)
        cores = [round(c, 1) for c in cores_raw]
        total_cpu = round(sum(cores_raw) / len(cores_raw), 1) if cores_raw else 0.0
        freq_obj = psutil.cpu_freq(percpu=False)
        freq = int(round(freq_obj.current)) if freq_obj and freq_obj.current else None
        freq_max = int(round(freq_obj.max)) if freq_obj and freq_obj.max else None
        temp = read_cpu_temp()

        # RAM y swap
        vm = psutil.virtual_memory()
        sw = psutil.swap_memory()

        # Disco (/)
        dk = psutil.disk_usage("/")

        # Red (solo interfaz física activa)
        net_now = psutil.net_io_counters(pernic=True)
        net_stats = psutil.net_if_stats()
        iface = pick_physical_iface(net_stats, net_now)
        rx_rate = 0
        tx_rate = 0
        rx_total = 0
        tx_total = 0
        if iface and iface in net_now:
            cur = net_now[iface]
            old = prev_net.get(iface)
            rx_total = int(cur.bytes_recv)
            tx_total = int(cur.bytes_sent)
            if old:
                rx_rate = max(0, int((cur.bytes_recv - old.bytes_recv) / dt))
                tx_rate = max(0, int((cur.bytes_sent - old.bytes_sent) / dt))
        prev_net = net_now

        # Procesos
        procs = read_procs(n_cpu)

        payload = {
            "cpu": {
                "total": total_cpu,
                "cores": cores,
                "freq": freq,
                "freqMax": freq_max,
                "temp": temp,
            },
            "ram": {
                "used": int(vm.used),
                "total": int(vm.total),
                "pct": round(vm.percent, 1),
                "cached": int(getattr(vm, "cached", 0)),
                "swapUsed": int(sw.used),
                "swapTotal": int(sw.total),
                "swapPct": round(sw.percent, 1),
            },
            "disk": {
                "used": int(dk.used),
                "total": int(dk.total),
                "pct": round(dk.percent, 1),
            },
            "net": {
                "iface": iface,
                "rx": rx_rate,
                "tx": tx_rate,
                "rxTotal": rx_total,
                "txTotal": tx_total,
            },
            "procs": procs,
        }

        try:
            sys.stdout.write(json.dumps(payload, separators=(",", ":")) + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            break


if __name__ == "__main__":
    main()
