# rutorrent-monolith-rootless

[![Download size of latest on amd64](https://img.shields.io/docker/image-size/ggajus/rutorrent-monolith-rootless/latest?arch=amd64&label=latest%20download%20%28amd64%29)](https://hub.docker.com/r/ggajus/rutorrent-monolith-rootless/tags?name=latest)
[![Download size of unstable on amd64](https://img.shields.io/docker/image-size/ggajus/rutorrent-monolith-rootless/unstable?arch=amd64&label=unstable%20download%20%28amd64%29)](https://hub.docker.com/r/ggajus/rutorrent-monolith-rootless/tags?name=unstable)

A small, rootless rTorrent and ruTorrent container for Podman and Docker on `linux/amd64` and `linux/arm64`.
Every process runs as `ops` (UID 1000) from startup.

## Quick start

The [Compose file](compose.yml) publishes the web UI on all interfaces with authentication off by default. Set [credentials](#authentication) before starting on a shared network.

```sh
mkdir rutorrent-monolith && cd rutorrent-monolith
wget https://codeberg.org/gajus/rutorrent-monolith-rootless/raw/branch/main/compose.yml
mkdir -p volumes/config volumes/downloads
podman compose up -d
```

For Docker, remove the Podman-specific `userns_mode` line from `compose.yml` and use `docker compose up -d` for the last step. Both directories must be writable by the container user.

Once started, ruTorrent is accessible at <http://localhost:8080>.

## Image tags

| Tag | When to use it |
| --- | --- |
| `latest` | Recommended for everyday use. Manually promoted after testing. |
| `unstable` | Try new releases as soon as automated checks pass. |
| `v5.3.25-v0.16.28-r1` | Pin a specific ruTorrent version, rTorrent version and image revision. |

## Storage and ports

| Container path or port | Purpose |
| --- | --- |
| `/config` | rTorrent sessions, ruTorrent settings and plugin data |
| `/downloads` | Downloaded files |
| `8080/tcp` | ruTorrent web UI and XML-RPC |
| `50000/tcp` | Incoming peer connections |
| `6881/udp` | DHT |

To customize rTorrent, copy [rtorrent.custom](rtorrent.custom) to `volumes/config/rtorrent.custom` on the host and restart the container.

## Authentication

Set both `HTTP_USERNAME` and `HTTP_PASSWORD` in the Compose file to enable HTTP Basic authentication. Set `AUTH_LEVEL` to `ALL` (default), `WEBUI` or `RPC2` to choose which endpoints require credentials.

## Project

[Codeberg](https://codeberg.org/gajus/rutorrent-monolith-rootless) hosts development, issues and pull requests. GitHub is a mirror. See [Maintenance](MAINTENANCE.md) for tests and releases.

Inspired by [CrazyMax’s rtorrent-rutorrent image](https://github.com/crazy-max/docker-rtorrent-rutorrent) and [home-operations containers](https://github.com/home-operations/containers).
