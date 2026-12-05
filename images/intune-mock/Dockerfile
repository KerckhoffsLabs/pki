# Intune mock from scep-intune: a test double of Entra ID, Graph discovery and the Intune SCEP API.
# For local development and tests only (docs/local-development.md); never deploy it in production.
# CI builds it to keep it working, but releases don't publish it: build it where you need it.
# Keep SCEP_INTUNE_COMMIT the same as in images/step-intune, so the mock matches the bridge.
FROM cgr.dev/chainguard/wolfi-base:latest@sha256:dbcc3a4a3b1b9e68420a4742940aa6267c97e61811736a5fef0918a06ade1827 AS build

RUN apk add --no-cache go-1.27 git

ARG SCEP_INTUNE_COMMIT=e5f97008aa53dd84c734f2b998e539d235f9677d
WORKDIR /src
RUN git init -q . \
    && git remote add origin https://github.com/KerckhoffsLabs/scep-intune.git \
    && git fetch -q --depth 1 origin "${SCEP_INTUNE_COMMIT}" \
    && git checkout -q FETCH_HEAD
RUN go mod download
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /intune-mock ./cmd/intune-mock

FROM cgr.dev/chainguard/static:latest@sha256:fc42af33e643f20d08baf03cddcc1c02ba57052dfb02edb0d79f3fc47bcea8d9
COPY --from=build /intune-mock /usr/local/bin/intune-mock
USER nonroot:nonroot
# Configured with MOCK_* environment variables (MOCK_CERT, MOCK_KEY, MOCK_BASE_URL, ...).
ENTRYPOINT ["/usr/local/bin/intune-mock"]
