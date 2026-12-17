# GitHub self-hosted runners

This Compose project runs ephemeral GitHub Actions runners for one repository. Each runner accepts one job, exits, and is restarted by Docker Compose so it can register for another job. GitHub deregisters an ephemeral runner after its job; the entrypoint clears the local registration marker before the container restarts. The Compose service is named `github-runner`.

The container itself is restarted in place, not replaced. Its filesystem and runner work directory persist between jobs, so this setup does not provide a fresh container environment for every job.

Runners have the labels `self-hosted`, `linux`, and `x64` by default, and are named `ubuntu-<container-hostname>`. Use an x86-64 Ubuntu host unless you update the architecture label and verify the runner image for your host.

## Requirements

- An Ubuntu server with Docker Engine and the Docker Compose v2 plugin installed.
- Outbound HTTPS access to GitHub.
- A GitHub personal access token (PAT) that can manage runners for the target repository.

## Configure

1. Copy `.env.example` to `.env` if you do not already have a `.env` file:

   ```sh
   cp .env.example .env
   chmod 600 .env
   ```

2. Create a fine-grained PAT from [GitHub's token settings](https://github.com/settings/personal-access-tokens/new):

   - Choose the account that owns the repository as the resource owner.
   - Select **Only select repositories**, then choose the target repository.
   - Under **Repository permissions**, set **Administration** to **Read and write**.
   - Set an expiration that fits your rotation policy, then generate and copy the token.

   This PAT is used to request a fresh, short-lived runner registration token each time a container starts. Do not put a runner registration token in `.env`.

3. Set `REPO_OWNER`, `REPO_NAME`, and `GITHUB_PAT` in `.env`. Keep the PAT private and do not commit `.env`.

4. Set `DOCKER_GID` to the numeric group ID that owns the Docker socket on the Ubuntu host:

   ```sh
   stat -c '%g' /var/run/docker.sock
   ```

   Put the resulting number in `.env`. Do not assume it is `999`; it depends on the host. The runner image runs as a non-root user. `group_add` gives that user membership in the socket's group, allowing Docker CLI commands inside jobs to use the host Docker daemon.

   If your workflows do not need Docker, remove the Docker socket volume and `group_add` from `docker-compose.yaml` instead.

5. Optionally customize runner labels and names in `.env`:

   ```dotenv
   RUNNER_LABELS=docker,ci
   RUNNER_NAME_PREFIX=build
   ```

   `RUNNER_LABELS` is a comma-separated list appended to the default labels. `RUNNER_NAME_PREFIX` is prepended to each container's hostname, keeping names unique when several runners run at once. For example, to target the `docker` label in a workflow:

   ```yaml
   runs-on: [self-hosted, linux, x64, docker]
   ```

## Start runners

From this directory, pull the runner image and start three runner containers:

```sh
docker compose pull
docker compose up -d --scale github-runner=3
```

Check status and follow logs:

```sh
docker compose ps
docker compose logs -f github-runner
```

## Check CPU and memory

Check the Ubuntu host's available CPU cores and memory:

```sh
nproc
free -h
```

View live CPU and memory usage for each runner container:

```sh
docker stats
```

Press `Ctrl-C` to exit. For a one-time snapshot, use `docker stats --no-stream`. The Compose configuration sets a limit of 2 CPUs and 2 GiB of memory per runner, so three runners can use up to 6 CPUs and 6 GiB in total. Leave additional capacity for Ubuntu and Docker.

To change the number of runners, repeat `docker compose up` with a different `--scale` value, for example:

```sh
docker compose up -d --scale github-runner=1
```

To stop and remove the containers:

```sh
docker compose down
```

GitHub automatically deregisters an ephemeral runner after it completes a job. If a runner stops before completing a job, GitHub may retain it as offline; check **Repository Settings → Actions → Runners** and remove a stale entry if needed. GitHub also automatically removes an ephemeral runner that has not connected for more than one day.

## Security

The Docker socket mount gives jobs access to the Ubuntu host's Docker daemon. A workflow with that access can gain control of the host; Docker group access is effectively root-equivalent. Only use this setup for repositories and workflows you trust. Do not expose these runners to untrusted pull requests or other untrusted code.

The PAT in `.env` is a long-lived credential. Do not commit `.env` or print its contents in logs. The included `.gitignore` excludes it from Git.
