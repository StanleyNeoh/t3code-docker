# Run T3 Code with Codex on Coolify

This unofficial setup runs the [T3 Code](https://github.com/pingdotgg/t3code) web UI and server in one non-root container. It includes the Codex CLI, GitHub CLI (`gh`), Git, SSH, Node.js, npm, and Bun (`bun` and `bunx`). The Dockerfile supports Linux on x86-64 and ARM64.

## Deploy with Compose

1. Put these files in a Git repository that Coolify can read. Point a dedicated hostname such as `t3.example.com` at your Coolify server.
2. Create a [Git-based Docker Compose application](https://coolify.io/docs/applications/builds/docker-compose) in Coolify. Select **Compose** as the build strategy, set **Base Directory** to `/` and **Docker Compose Location** to `/docker-compose.yml`. The build needs the adjacent `Dockerfile`.
3. Under **Domains**, select the `t3code` service and enter `https://t3.example.com:3773` with your hostname. Keep **Force HTTPS** enabled. The port tells Coolify where to route HTTP and WebSocket traffic inside Docker. Leave host port mappings empty.
4. Deploy one replica and wait for it to become healthy. No environment variables or provider keys are required to start.

## Deploy without Git

You can also create a [Dockerfile application without Git](https://coolify.io/docs/applications/builds/dockerfile). Paste the entire [Dockerfile](./Dockerfile) into Coolify, set **Ports Exposes** to `3773` and assign your HTTPS domain. Before deploying, add two persistent Docker volumes at `/home/node` and `/workspace`. Compose configures these automatically when using the Git-based method.

## Pair your browser

Open the running container's **Terminal** in Coolify. Use your public HTTPS address **without** `:3773`.

```sh
t3 auth pairing create --base-url https://t3.example.com --ttl 5m
```

Open the **Pair URL** from the output within five minutes. Repeat for each new device. You can revoke sessions under **Settings → Sharing & access**.

> [!WARNING]
> Anyone with an unused pairing link can gain terminal access to the container, including its projects and credentials. Keep the link private and use HTTPS. The container suppresses server stdout because T3 prints a pairing credential there at startup.

## Connect the mobile app

Generate a fresh pairing link for the phone. In the T3 Code app, tap **Connect locally instead** or **Settings → Environments → Add environment**. Paste the entire **Pair URL** into **Address** to fill in both fields, then tap **✓**. If the phone is already paired, retry the saved environment.

### Browser works but the phone reports a WebSocket error

In **Sharing & access → Clients**, **Can connect** means a device has permission. **Now** indicates a live connection.

Traefik can send `X-Forwarded-Proto: wss` for a secure WebSocket. T3 Code 0.1.18 expects `https` when verifying the mobile app's signed request to `/ws`. The Compose file defines a [Coolify middleware](https://coolify.io/docs/core/networking/proxy/traefik/custom-middlewares) named `t3code-https` that sets this header. Keep the public connection on HTTPS.

After updating the Compose file, redeploy in Coolify and retry on the phone. If it still fails, check that the generated HTTPS router's `.middlewares` label includes `t3code-https`. For a Dockerfile-only deployment, add the middleware label from [docker-compose.yml](./docker-compose.yml) to **Container labels** and append `t3code-https` to the existing HTTPS router's middleware list. Preserve existing entries and redeploy.

## Sign in to Codex

Pairing gives your browser access to T3 Code. For Codex, enable [device code login](https://developers.openai.com/codex/auth/#login-on-headless-devices) in your ChatGPT security settings if required. For managed workspaces, your administrator controls this option.

Run the following in the container terminal. Follow the link and enter the code in your browser, then check the login status.

```sh
codex login --device-auth
codex login status
```

You can also sign in through **Settings → Providers → Codex** in T3 Code. Choose **Sign in** for ChatGPT or **Use API key** for an API key. You only need [one sign-in method](https://github.com/pingdotgg/t3code/blob/v0.1.18/docs/user/providers-codex.md).

## Start a project

Clone a repository into `/workspace` from the container terminal. For example, run `git clone https://github.com/OWNER/REPO.git /workspace/REPO` with your repository details. Add `/workspace/REPO` as a project in T3 Code and start a Codex thread.

> [!IMPORTANT]
> T3 Code defaults to [Full access](https://github.com/pingdotgg/t3code/blob/v0.1.18/docs/user/permission-modes.md) for new threads. Commands can run without approval and access both volumes. Use trusted repositories and keep the host Docker socket out of the container.
>
> Some Docker hosts block the user namespaces required by [Codex's Linux sandbox](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/linux-sandbox/README.md). If restricted commands fail with a `bwrap` error, check with `codex sandbox linux -- /bin/true` in the container. If you require those modes, use a host that supports nested user namespaces.

## Storage and upgrades

| Compose volume | Container path | Contents |
| --- | --- | --- |
| `home` | `/home/node` | T3 database and threads in `.t3`, Codex login and config in `.codex`, SSH keys and Git configuration |
| `projects` | `/workspace` | Repositories and working files |

Stop the service before backing up both volumes. Protect backups like credentials. Keep the volumes when redeploying. Running `docker compose down -v` deletes them.

To upgrade, update the T3 version and both Linux SHA-256 values from the [upstream release](https://github.com/pingdotgg/t3code/releases) in the Dockerfile. Update the pinned `@openai/codex` version and `oven/bun` image tag there as needed, then rebuild and redeploy.

## Try it locally

Run these commands from this directory with Docker Compose installed. The published port is restricted to this machine.

```sh
docker compose build
docker compose run -d --rm --name t3-local -p 127.0.0.1:3773:3773 t3code
```

Once `docker ps` shows `t3-local` as healthy, create a local pairing link.

```sh
docker exec t3-local t3 auth pairing create --base-url http://127.0.0.1:3773 --ttl 5m
```

Open the **Pair URL**. Run `docker stop t3-local` when finished. Your named volumes persist.
