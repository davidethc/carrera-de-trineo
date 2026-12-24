FROM rust:1-slim-bookworm AS build
WORKDIR /app
# Un proceso a la vez: Docker Desktop suele tener 2 GB y compilar con todos
# los núcleos lo deja sin memoria. En un servidor de CI: --build-arg JOBS=8
ARG JOBS=1
ENV CARGO_BUILD_JOBS=$JOBS
COPY Cargo.toml Cargo.lock ./
COPY migrations ./migrations
COPY src ./src
# Las cachés conservan las dependencias compiladas entre construcciones.
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/app/target \
    cargo build --release --locked && cp target/release/trineo-backend /trineo-backend

FROM debian:bookworm-slim
COPY --from=build /trineo-backend /usr/local/bin/
USER nobody
EXPOSE 8080
CMD ["trineo-backend"]
