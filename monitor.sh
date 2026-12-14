#!/bin/sh

set -u

INTERVAL="${CHECK_INTERVAL:-30}"
DNS_SERVER="${DNS_SERVER:-}"
TEST_URL="${TEST_URL:-https://www.cloudflare.com/cdn-cgi/trace}"
HEARTBEAT_URL="${HEARTBEAT_URL:-}"

log() {
    echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') $*"
}

resolve_dns() {
    nslookup -type=A "$1" "$DNS_SERVER" 2>/dev/null |
        awk '/^Address: / && $2 ~ /^[0-9]+\./ { ip=$2 } END { print ip }'
}

while true; do
    DNS_OK=0
    INTERNET_OK=0

    URL_HOST=$(printf '%s\n' "$TEST_URL" |
        sed -E 's#^https?://([^/:]+).*#\1#')

    URL_PORT=443
    case "$TEST_URL" in
        http://*) URL_PORT=80 ;;
    esac

    # Resolve TEST_URL hostname using configured DNS server
    if [ -n "$DNS_SERVER" ]; then
        URL_IP=$(resolve_dns "$URL_HOST")

        if [ -n "$URL_IP" ]; then
            DNS_OK=1
        fi
    else
        log "DNS FAILED: DNS_SERVER is not configured"
    fi

    # HTTPS test using the resolved IP
    if [ "$DNS_OK" = "1" ]; then
        if curl \
            --ipv4 \
            --resolve "${URL_HOST}:${URL_PORT}:${URL_IP}" \
            --fail \
            --silent \
            --show-error \
            --max-time 10 \
            "$TEST_URL" >/dev/null 2>&1; then
            INTERNET_OK=1
        fi
    fi

    if [ "$DNS_OK" = "1" ] && [ "$INTERNET_OK" = "1" ]; then
        STATUS="UP"
    else
        STATUS="DOWN"
    fi

    log "DNS=$DNS_OK INTERNET=$INTERNET_OK STATUS=$STATUS"

    # Send heartbeat only when DNS + Internet are working
    if [ -n "$HEARTBEAT_URL" ]; then
        if [ "$STATUS" = "UP" ]; then
            if curl \
                --fail \
                --silent \
                --show-error \
                --max-time 10 \
                "$HEARTBEAT_URL" >/dev/null 2>&1; then
                log "Heartbeat sent"
            else
                log "Heartbeat FAILED"
            fi
        else
            log "Heartbeat NOT sent because network is DOWN"
        fi
    fi

    sleep "$INTERVAL"
done
