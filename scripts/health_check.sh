#!/bin/bash
# health_check.sh - simple server health report
LOG_DIR=/var/log/toolkit
DISK_LIMIT=${DISK_LIMIT:-80}          # NEW: default 80, can be overridden for testing
mkdir -p "$LOG_DIR"

HOST=$(hostname)
NOW=$(date '+%Y-%m-%d %H:%M:%S')
DISK_USED=$(df --output=pcent / | tail -1 | tr -dc '0-9')
MEM_USED=$(free | awk '/Mem:/ {printf "%d", $3/$2*100}')
LOAD=$(awk '{print $1}' /proc/loadavg)                                          # NEW
FAILED=$(systemctl --failed --no-legend | wc -l)                                # NEW
SSH_FAILS=$(journalctl -u sshd --since today 2>/dev/null | grep -Ec "Failed password|Invalid user")   # NEW

{
  echo "===== Health report: $HOST | $NOW ====="
  echo "Disk used (/)     : ${DISK_USED}%"
  echo "Memory used       : ${MEM_USED}%"
  echo "Load (1 min)      : $LOAD"                                              # NEW
  echo "Failed services   : $FAILED"                                            # NEW
  echo "Failed SSH logins : $SSH_FAILS (today)"                                 # NEW
} | tee -a "$LOG_DIR/health.log"

# NEW: alerts
if [ "$DISK_USED" -ge "$DISK_LIMIT" ]; then
  echo "$NOW ALERT: disk at ${DISK_USED}% on $HOST (limit ${DISK_LIMIT}%)" >> "$LOG_DIR/alerts.log"
  logger -p user.crit "health_check: disk at ${DISK_USED}%"
fi
if [ "$FAILED" -gt 0 ]; then
  echo "$NOW ALERT: $FAILED failed service(s) on $HOST" >> "$LOG_DIR/alerts.log"
fi














