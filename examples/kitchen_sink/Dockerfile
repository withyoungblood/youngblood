# Builds the app for a Linux server. `youngblood deploy` uses this file.

# This stage runs on the processor of the computer that builds, and compiles for the server's.
FROM --platform=$BUILDPLATFORM ubuntu:24.04 AS build
ARG BUILDARCH
ARG TARGETARCH
RUN case "$TARGETARCH" in \
      amd64) gcc=gcc-x86-64-linux-gnu ;; \
      arm64) gcc=gcc-aarch64-linux-gnu ;; \
      *) echo "Blood cannot compile for $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    if [ "$TARGETARCH" = "$BUILDARCH" ]; then libc=libc6-dev; else libc="libc6-dev-$TARGETARCH-cross"; fi; \
    apt-get update && \
    apt-get install -y --no-install-recommends ca-certificates clang curl git lld "$gcc" "$libc"

ARG BLOOD_VERSION=0.0.23
ARG BLOOD_INSTALLER_SHA256=efcfc001edd1fe2ca77705a0efbed7b780ce7efc7516ed6d64ec13699e1c6fc3
RUN curl -fsSL --retry 3 "https://raw.githubusercontent.com/anomalyco/blood/v$BLOOD_VERSION/tools/install/install.sh" -o /tmp/blood.sh && \
    echo "$BLOOD_INSTALLER_SHA256  /tmp/blood.sh" | sha256sum -c - && \
    sh /tmp/blood.sh --version "$BLOOD_VERSION"
ENV PATH="/root/.blood/bin:$PATH"

# Git reads the token from a secret of the build, only when GitHub asks for it. The token is never in the image.
RUN git config --global credential.https://github.com.helper \
    '!f() { echo username=x-access-token; echo "password=$(cat /run/secrets/GITHUB_TOKEN)"; }; f'

WORKDIR /app
COPY package.blood package.lock ./
RUN --mount=type=secret,id=GITHUB_TOKEN blood pkg fetch

COPY . .
RUN case "$TARGETARCH" in amd64) cpu=x86_64 ;; arm64) cpu=aarch64 ;; esac; \
    blood build kitchen_sink.main --release --target "$cpu-unknown-linux-gnu" -o /out/kitchen_sink && \
    mkdir -p /out/data public && cp -R public /out/public

# The image has the program, the folder public and the certificates that it trusts, and no compiler or source code.
FROM ubuntu:24.04
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=build --chown=1000:1000 --chmod=700 /out/data /data
COPY --from=build /out/kitchen_sink /usr/local/bin/
COPY --from=build /out/public /app/public
USER 1000:1000
# The database and the uploaded files are in this folder. config/deploy.yml keeps it between versions.
WORKDIR /data
ENV KITCHEN_SINK_DB=/data/kitchen_sink.db KITCHEN_SINK_PUBLIC=/app/public KITCHEN_SINK_BIND=0.0.0.0
EXPOSE 12080
CMD ["kitchen_sink"]
