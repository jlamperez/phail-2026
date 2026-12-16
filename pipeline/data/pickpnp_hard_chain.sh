#!/usr/bin/env bash
# Starts diag/pickpnp_hard_watchdog.sh (1,500 pick and 800 pick-and-place demos, last batch start 12:00) when the next-to watchdog
# (pid in $1) ends. To cancel before the start: kill the pid of this script.
cd ${B}
while kill -0 $1 2>/dev/null; do sleep 60; done
sleep 120
echo "$(date '+%F %T') next-to watchdog ended, start of pickpnp_hard"
exec bash diag/pickpnp_hard_watchdog.sh 1500 800 12:00
