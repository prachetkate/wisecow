#!/usr/bin/env bash
#
# log_analyzer.sh - Web server access log analyzer
# Author  : Prachet Kate
# Purpose : Summarise an nginx/Apache access log (combined format):
#           total requests, status code groups, 404 errors,
#           most requested pages and the busiest IP addresses.
#
# Usage   : ./log_analyzer.sh <logfile> [top_n]
# Example : ./log_analyzer.sh scripts/sample_access.log 3

LOGFILE="${1:-}"
TOP_N="${2:-5}"

if [ -z "$LOGFILE" ]; then
    echo "Usage: $0 <logfile> [top_n]" >&2
    exit 2
fi

if [ ! -r "$LOGFILE" ]; then
    echo "Error: cannot read '$LOGFILE'" >&2
    exit 1
fi

section() {
    echo
    echo "--- $1 ---"
}

total=$(wc -l < "$LOGFILE")
not_found=$(awk '$9 == 404' "$LOGFILE" | wc -l)

echo "=========================================="
echo " Access Log Report"
echo " File      : $LOGFILE"
echo " Generated : $(date '+%Y-%m-%d %H:%M:%S')"
echo "=========================================="
echo "Total requests : $total"
echo "404 errors     : $not_found"

section "Requests by status class"
awk '{ class = substr($9, 1, 1) "xx"; count[class]++ }
     END { for (c in count) printf "%-5s %d\n", c, count[c] }' "$LOGFILE" | sort

section "Top $TOP_N requested pages"
awk '{ print $7 }' "$LOGFILE" | sort | uniq -c | sort -rn | head -n "$TOP_N"

section "Top $TOP_N IP addresses"
awk '{ print $1 }' "$LOGFILE" | sort | uniq -c | sort -rn | head -n "$TOP_N"

section "Pages that returned 404"
awk '$9 == 404 { print $7 }' "$LOGFILE" | sort | uniq -c | sort -rn
