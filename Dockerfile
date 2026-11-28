FROM debian:trixie-slim

LABEL org.opencontainers.image.source="https://github.com/NonOps/nosrc"

ARG TARGETARCH
COPY nosrc-linux-${TARGETARCH} /usr/local/bin/nosrc

RUN groupadd --system --gid 10001 nosrc \
    && useradd --system --uid 10001 --gid nosrc --home-dir /var/lib/nosrc \
       --create-home --shell /usr/sbin/nologin nosrc \
    && chmod 0555 /usr/local/bin/nosrc

USER 10001:10001
WORKDIR /var/lib/nosrc

ENTRYPOINT ["/usr/local/bin/nosrc"]
