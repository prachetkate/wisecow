#!/usr/bin/env bash
#
# health_check.sh - Application health checker
# Author  : Prachet Kate
# Purpose : Decide whether an application is UP or DOWN by looking at the
#           HTTP status code it returns.
#
# Usage   : ./health_check.sh -u <url> [-t timeout] [-r retries] [-l logfile] [-k]
# Exit    : 0 = application is UP, 1 = application is DOWN, 2 = bad usage

URL=""
TIMEOUT=5
RETRIES=3
INSECURE=""
LOGFILE="health_check.log"

usage() {
    cat <<USAGE
Usage: $0 -u <url> [-t timeout_sec] [-r retries] [-l logfile] [-k]
  -u  URL of the application to check (required)
  -t  timeout for each request in seconds (default: 5)
  -r  attempts before the app is reported DOWN (default: 3)
  -l  log file (default: health_check.log)
  -k  accept self-signed TLS certificates
USAGE
    exit 2
}

while getopts "u:t:r:l:kh" opt; do
    case "$opt" in
        u) URL="$OPTARG" ;;
        t) TIMEOUT="$OPTARG" ;;
        r) RETRIES="$OPTARG" ;;
        l) LOGFILE="$OPTARG" ;;
        k) INSECURE="-k" ;;
        *) usage ;;
    esac
done

[ -z "$URL" ] && usage

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*" | tee -a "$LOGFILE"
}

# Returns only the HTTP status code. curl prints 000 when nothing answers.
get_status() {
    curl -s $INSECURE -o /dev/null --max-time "$TIMEOUT" -w "%{http_code}" "$URL"
}

attempt=1
code="000"

while [ "$attempt" -le "$RETRIES" ]; do
    code=$(get_status)

    # 2xx (success) and 3xx (redirect) mean the application is serving requests
    if [[ "$code" =~ ^[23][0-9][0-9]$ ]]; then
        log "UP   - $URL answered HTTP $code (attempt $attempt/$RETRIES)"
        exit 0
    fi

    log "WARN - $URL answered HTTP $code (attempt $attempt/$RETRIES)"
    attempt=$((attempt + 1))
    [ "$attempt" -le "$RETRIES" ] && sleep 2
done

log "DOWN - $URL is not healthy after $RETRIES attempts (last HTTP code: $code)"
exit 1
