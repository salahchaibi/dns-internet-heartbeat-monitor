FROM alpine:3.22

RUN apk add --no-cache \
    curl \
    bind-tools \
    ca-certificates \
    iputils

COPY monitor.sh /monitor.sh
RUN chmod +x /monitor.sh

ENTRYPOINT ["/monitor.sh"]