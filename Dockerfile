# Multi-stage minimal container image for ECHO v2 node (`echo-server`)
# Supports both full federated node mode and `--public-rendezvous` stateless mode.

FROM rust:1.85-bookworm AS builder
WORKDIR /src
COPY Cargo.toml clippy.toml ./
COPY crates/ ./crates/
COPY apps/echo-client/src-tauri/ ./apps/echo-client/src-tauri/
RUN cargo build --release -p echo-server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*
COPY --from=builder /src/target/release/echo-server /usr/local/bin/echo-server
EXPOSE 7443/tcp
EXPOSE 7443/udp
ENTRYPOINT ["/usr/local/bin/echo-server"]
CMD ["--bind", "0.0.0.0:7443"]
