#!/bin/sh
# Soak test for the resource manager's priority rule, on this machine: load every core twice over, once at normal
# priority and once at the background priority swarm gives its sessions (macOS taskpolicy -b, Linux nice 10), and
# time a fixed slice of foreground work meanwhile (what an app's main thread does between frames). Background load must leave it fast: p95 under
# LIMIT_MS (default 100). An idle reading comes first, for scale. (Process start time is the wrong measure: on Apple
# Silicon background work runs on the efficiency cores and leaves the performance cores at a low idle clock, which makes
# a short start a few ms slower even though nothing competes.) Run by hand, about a minute: sh test/soak.sh
set -e
limit=${LIMIT_MS:-100} n=$(( $(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu) * 2 ))
lower() { if [ "$(uname)" = Darwin ]; then taskpolicy -b -p "$1"; else renice -n 10 -p "$1" >/dev/null; fi; }
probe() { python3 - <<'PY'
import time
t = []
for _ in range(60):
    s = time.perf_counter(); sum(range(300000)); t.append((time.perf_counter() - s) * 1000); time.sleep(0.2)
t.sort(); print(f"{t[len(t) // 2]:.1f} {t[int(len(t) * 0.95)]:.1f}")
PY
}
run() { pids=""; i=0; while [ $i -lt "$n" ]; do yes > /dev/null & pids="$pids $!"; [ "$1" = normal ] || lower $!; i=$((i + 1)); done
  sleep 2; r=$(probe); kill $pids 2>/dev/null; wait 2>/dev/null || true; echo "$r"; }
set -- $(probe); im=$1 ip=$2
set -- $(run normal); nm=$1 np=$2
set -- $(run background); bm=$1 bp=$2
echo "foreground work slice, p50/p95 ms: idle ${im}/${ip}; $n busy processes at normal priority ${nm}/${np}; at background priority ${bm}/${bp}"
awk -v p="$bp" -v l="$limit" 'BEGIN { exit !(p < l) }' && echo "ok: under ${limit} ms" || { echo "FAIL: background p95 ${bp} ms is over ${limit} ms"; exit 1; }
