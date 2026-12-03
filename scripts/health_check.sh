#!/bin/bash
# health_check.sh - simple server health report
LOG_DIR=/var/log/toolkit
mkdir -p "$LOG_DIR"

HOST=$(hostname)
NOW=$(date '+%Y-%m-%d %H:%M:%S')
DISK_USED=$(df --output=pcent / | tail -1 | tr -dc '0-9')
MEM_USED=$(free | awk '/Mem:/ {printf "%d", $3/$2*100}')

{
  echo "===== Health report: $HOST | $NOW ====="
  echo "Disk used (/)  : ${DISK_USED}%"
  echo "Memory used    : ${MEM_USED}%"
} | tee -a "$LOG_DIR/health.log"
