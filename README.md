# rutorrent-monolith-rootless

A lightweight, fully rootless Podman/Docker container running rTorrent and ruTorrent. This container runs entirely as a non-root user without any initialization processes that start as root and drop privileges, in contrast to alternatives that use init systems like s6-overlay.

> **Note:** Active development, issues, and pull requests for this project are hosted on [Codeberg](https://codeberg.org/gajus/rutorrent-monolith-rootless). The GitHub repository is maintained solely as an automated mirror.

## Features

- **Fully Rootless**: runs as user `ops` (UID 1000) from container start
- **Configurable rtorrent.rc**: a minimal default configuration imports `rutorrent.custom` from `/config`
- **Persistent RuTorrent and plugin settings**: all ruTorrent state data resides under `/config/rutorrent`
- **Tiny Size**: rarely used plugins like `rutracker_check`, `_cloudflare` or `spectrogram` have been removed with their dependencies for a smaller image size (16 MB)
- **Multi-Arch Images**: published for `linux/amd64` and `linux/arm64`

## Quick Start
The built image can be downloaded from [Docker Hub](https://hub.docker.com/r/ggajus/rutorrent-monolith-rootless)

### 1. Download Docker Compose File
```bash
mkdir rutorrent-monolith && cd rutorrent-monolith
wget https://codeberg.org/gajus/rutorrent-monolith-rootless/raw/branch/main/compose.yml
```

### 2. Create Required Mount Folders
```bash
mkdir -p ./volumes/config ./volumes/downloads
```

### 3a. Start Using Podman Compose
```bash
podman compose up
```

### 3b. Start Using Docker Compose
```bash
docker compose up
```
ruTorrent is then reachable at `http://localhost:8080`.

## Image Tags

Images are tagged using the format:

```text
v<rutorrent-version>-v<rtorrent-version>-r<revision>
```

Example:

```text
v5.3.1-v0.16.11-r1
```

The `latest` tag points to the latest tested stable version. The `unstable` tag points to the newest ruTorrent/rTorrent combination, which may not be reliable.

## Release checks

Forgejo checks upstream releases daily at 04:17 UTC. When either version increases, both architectures must pass the smoke and transfer tests. Release builds are staged on Docker Hub by digest so the tests run against the exact images used for publication.

The scheduled job needs permission to push to `main` and create tags. It commits both pins together, creates an `r0` tag and publishes the version and `unstable`. To promote a tested release, run **Promote Docker Image** with its version tag as the source and `latest` as the target.

Run the checks locally from the repository root with Docker or set `DOCKER=podman` for the container tests.

```sh
test/update.sh
docker build -t rutorrent-test .
test/smoke.sh rutorrent-test
test/transfer.sh rutorrent-test
```

The transfer test uses two rTorrent processes on isolated loopback. It compares a 1 MiB download with its source and checks that the completed torrent survives a restart.

### Recover a failed publication

If Forgejo pushed the Git tag but Docker Hub publication failed, the daily check will see the updated pins and skip that release. Once the issue is fixed, push the next unused revision on the same commit. For example, to retry a failed `r0` release as `r1`, run

```sh
git fetch origin --tags
git tag v5.3.30-v0.16.32-r1 v5.3.30-v0.16.32-r0
git push origin refs/tags/v5.3.30-v0.16.32-r1
```

This rebuilds and tests both architectures before updating `unstable`. Skip the retry if a newer release has already replaced it.

## Volumes

- `/downloads`: Default download location for torrents
- `/config`: State directory (sessions, settings, state files)

## Ports
- `6881 (UDP)`: rTorrent DHT
- `8080`: ruTorrent web UI
- `50000`: rTorrent incoming

## Configuration

- rTorrent config: `/etc/rtorrent.rc` (imports rutorrent.custom from /config)
- ruTorrent config: `/var/www/rutorrent/conf/config.php`
- Nginx config: `/etc/nginx/nginx.conf`

The image includes a minimal rTorrent rc configuration file. All further configuration should be be done through `/config/rtorrent.custom` mounted from the host. A template is provided at the root of this repo.

### Environment Variables
| Variable | Description | Default |
| :--- | :--- | :--- |
| `HTTP_USERNAME` | Username for HTTP Basic Authentication. | (None) |
| `HTTP_PASSWORD` | Password for HTTP Basic Authentication. | (None) |
| `AUTH_LEVEL` | HTTP Basic Auth Scope: `WEBUI`, `RPC2`, or `ALL`. | ALL if credentials are set |

## Credits
Inspired by [CrazyMax’s rtorrent-rutorrent image](https://github.com/crazy-max/docker-rtorrent-rutorrent) and [home-operations containers](https://github.com/home-operations/containers).
