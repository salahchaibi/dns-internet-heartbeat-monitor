#!/bin/sh

set -u

INTERVAL="${CHECK_INTERVAL:-30}"
DNS_SERVER="${DNS_SERVER:-}"
TEST_DOMAIN="${TEST_DOMAIN:-example.com}"
TEST_URL="${TEST_URL:-https://www.cloudflare.com/cdn-cgi/trace}"
HEARTBEAT_URL="${HEARTBEAT_URL:-}"

log() {
    echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') $*"
}

while true; do
    DNS_OK=0
    INTERNET_OK=0

    # DNS test
    if [ -n "$DNS_SERVER" ]; then
        if nslookup "$TEST_DOMAIN" "$DNS_SERVER" >/dev/null 2>&1; then
            DNS_OK=1
        fi
    else
        if nslookup "$TEST_DOMAIN" >/dev/null 2>&1; then
            DNS_OK=1
        fi
    fi

    # HTTPS Internet test
    if curl \
        --fail \
        --silent \
        --show-error \
        --max-time 10 \
        "$TEST_URL" >/dev/null 2>&1; then
        INTERNET_OK=1
    fi

    if [ "$DNS_OK" = "1" ] && [ "$INTERNET_OK" = "1" ]; then
        STATUS="UP"
    else
        STATUS="DOWN"
    fi

    log "DNS=$DNS_OK INTERNET=$INTERNET_OK STATUS=$STATUS"

    # Send heartbeat only when container has working DNS + Internet
    if [ -n "$HEARTBEAT_URL" ]; then
        if [ "$STATUS" = "UP" ]; then
            curl \
                --fail \
                --silent \
                --show-error \
                --max-time 10 \
                "$HEARTBEAT_URL" \
                >/dev/null 2>&1

            if [ $? -eq 0 ]; then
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