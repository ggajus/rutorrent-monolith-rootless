# Maintenance

## Local checks

Run from the repository root. For Podman, use `podman build` and set `DOCKER=podman` for the container tests.

```sh
test/update.sh
docker build -t rutorrent-test .
test/smoke.sh rutorrent-test
test/transfer.sh rutorrent-test
```

The updater test uses simulated releases. The smoke test checks startup, versions, configuration, the web UI, RPC, plugins, logs and authentication. The transfer test downloads 1 MiB between two rTorrent processes on isolated loopback, compares the files and checks that the completed torrent survives a restart.

## Automated releases

The [Forgejo workflow](.forgejo/workflows/build-push.yaml) checks upstream releases daily at 04:17 UTC. It needs permission to push to `main` and create tags, plus the `DOCKER_USERNAME` and `DOCKER_PASSWORD` secrets for Docker Hub.

**To run the same check now**, open **Actions → Build and Push Docker Image → Run workflow** and select `main`. Other refs are skipped. A manual run publishes to `unstable` if an update passes all checks.

1. [Check for newer versions](scripts/update.sh) of ruTorrent and rTorrent. A new rTorrent version also needs a matching libtorrent tag. If both pins are current, skip the build.
2. Stage the amd64 and arm64 images on Docker Hub by digest. Run both container tests against each staged image.
3. Once both architectures pass, commit the Dockerfile and push the commit and `v<ruTorrent>-v<rTorrent>-r0` tag together.
4. Publish the tested digests under the version tag and `unstable`.

Pull requests test the checked-in versions locally on each runner. They never publish images.

## Promote to latest

After testing `unstable` on your instance, run [Promote Docker Image](.forgejo/workflows/promote-docker-channel.yml) in Forgejo. Enter the exact version tag you tested as the source and `latest` as the target. This keeps a newer `unstable` build from being promoted by mistake.

## Recover a failed publication

If Forgejo pushed the Git tag but Docker Hub publication failed, the daily check will see the updated pins and skip that release. Skip the retry if a newer release has already replaced it.

Once the issue is fixed, push the next unused revision on the original release commit. For example, to retry a failed `r0` release as `r1`, run

```sh
git fetch origin --tags
git tag v5.3.30-v0.16.32-r1 v5.3.30-v0.16.32-r0
git push origin refs/tags/v5.3.30-v0.16.32-r1
```

The new tag triggers a rebuild and tests on both architectures before updating `unstable`.
