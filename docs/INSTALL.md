# Installation and deployment

## Release binaries

Release archives are published for:

| Platform | Archive |
| --- | --- |
| Linux x86_64 (glibc 2.39+) | `nosrc-x86_64-unknown-linux-gnu.tar.gz` |
| Linux aarch64 (glibc 2.39+) | `nosrc-aarch64-unknown-linux-gnu.tar.gz` |
| macOS Apple Silicon | `nosrc-aarch64-apple-darwin.tar.gz` |
| Windows x86_64 (MSVC) | `nosrc-x86_64-pc-windows-msvc.zip` |

Linux binaries are built on Ubuntu 24.04 and require glibc 2.39 or later. These are glibc builds, not musl/static builds. Windows x86_64 binaries are built natively for the MSVC toolchain and distributed as ZIP archives.

Choose the archive matching the machine, then download and verify it. Example for Linux x86_64:

```sh
VERSION=v0.1
ASSET=nosrc-x86_64-unknown-linux-gnu.tar.gz
BASE="https://github.com/NonOps/nosrc/releases/download/$VERSION"

curl -fLO "$BASE/$ASSET"
curl -fLO "$BASE/SHA256SUMS"
grep "  $ASSET$" SHA256SUMS | sha256sum --check -
tar -xzf "$ASSET"
sudo install -m 0755 nosrc /usr/local/bin/nosrc
nosrc --help
```

Windows PowerShell example (run in a directory where you want the binary installed):

```powershell
$Version = "v0.1"
$Asset = "nosrc-x86_64-pc-windows-msvc.zip"
$Base = "https://github.com/NonOps/nosrc/releases/download/$Version"

Invoke-WebRequest "$Base/$Asset" -OutFile $Asset
Invoke-WebRequest "$Base/SHA256SUMS" -OutFile SHA256SUMS
$Expected = ((Select-String -Path SHA256SUMS -Pattern ([regex]::Escape($Asset))).Line -split '\s+')[0]
$Actual = (Get-FileHash -Algorithm SHA256 $Asset).Hash.ToLowerInvariant()
if ($Actual -ne $Expected) { throw "SHA-256 checksum mismatch" }
Expand-Archive $Asset -DestinationPath nosrc -Force
.\nosrc\nosrc.exe --help
```

Replace `VERSION` and `ASSET` with the release and platform you need. The checksum verifies downloaded bytes against the checksum file published alongside that release; it is not a signature or provenance attestation.

For a source install, use Rust 1.97 or later:

```sh
cargo install --path .
```

## Container image

The release workflow publishes a multi-architecture image to [GitHub Container Registry](https://ghcr.io/nonops/nosrc), for Linux amd64 and arm64. The image runs as the unprivileged UID/GID `10001:10001`.

An exported bundle can be served without an LLM key or provider access:

```sh
docker run --detach \
  --name nosrc \
  --restart unless-stopped \
  --publish 8080:8080 \
  --volume "$PWD/dist:/bundle:ro" \
  ghcr.io/nonops/nosrc:v0.1 \
  serve --bundle /bundle --bind 0.0.0.0 --port 8080
```

The bind mount is read-only. Keep the bundle directory operator-controlled. For a live synthesis workflow, run the binary directly with an operator SPEC and configure `LLM_API_KEY` through your secret manager; do not bake credentials into an image.

## systemd supervision

Release builds use `panic = "abort"`: an unexpected host panic exits the process. Run nosrc under a supervisor so it is restarted after an unexpected exit. For offline bundle serving, create a dedicated account and install this unit as `/etc/systemd/system/nosrc.service`:

```ini
[Unit]
Description=nosrc verified HTTP handler
After=network.target

[Service]
Type=simple
User=nosrc
Group=nosrc
WorkingDirectory=/var/lib/nosrc
ExecStart=/usr/local/bin/nosrc serve --bundle /var/lib/nosrc/bundle --bind 127.0.0.1 --port 8080
Restart=on-failure
RestartSec=5
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadOnlyPaths=/var/lib/nosrc/bundle

[Install]
WantedBy=multi-user.target
```

Create the `nosrc` user/group, install the exported bundle at `/var/lib/nosrc/bundle`, and grant that account read/traverse access to the bundle. Then enable the service:

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now nosrc
sudo systemctl status nosrc
```

Use `systemctl restart nosrc` after replacing the bundle. The unit intentionally serves an already-verified offline bundle and needs no model-provider credentials. Place a reverse proxy in front if TLS or external routing is required; nosrc defaults to loopback.

## Health and readiness

- `GET /healthz` reports process liveness.
- `GET /readyz` reports readiness only after a verified generation is active.
- `GET /_nosrc/status` reports active generation, readiness, and runtime telemetry.

A supervisor restart policy handles process exit; readiness checks should be used by the surrounding deployment to decide whether the instance should receive traffic.
