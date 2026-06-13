# Deploy Coder on Koyeb

Koyeb's default Go buildpack uses an older Heroku builder that does not include
Go 1.26.2, which the main Coder repository requires. Deploy the published
container image or build from the root `Dockerfile` instead.

## Container image

Release images are published to GitHub Container Registry, similar to
[zt-ui](https://github.com/DamilolaAlao/zt-ui/pkgs/container/zt-ui):

```text
ghcr.io/easydeploydev/coder:latest
ghcr.io/easydeploydev/coder:vYYYY.M.D
```

Create a release by pushing a tag that matches `vYYYY.M.D`, for example
`v2026.6.13`. GitHub Actions builds a multi-arch image and publishes it to
GHCR.

Pull the image locally:

```bash
docker pull ghcr.io/easydeploydev/coder:latest
docker run --rm -p 8080:8080 \
  ghcr.io/easydeploydev/coder:latest \
  /opt/coder server --http-address 0.0.0.0:8080 --access-url http://localhost:8080
```

GHCR packages are private by default after the first publish. The release
workflow sets the package visibility to public so platforms like Koyeb can pull
the image without registry credentials. If Koyeb reports
`Access denied to remote registry`, either make the package public manually
(GitHub → Packages → `coder` → Package settings → Change visibility) or add a
Koyeb registry secret with a GitHub PAT that has `read:packages`.

## Deploy on Koyeb

### Option A: Pre-built GHCR image

1. Create a Koyeb Service from the container registry.
2. Use image `ghcr.io/easydeploydev/coder:latest` (or a release tag).
3. Attach PostgreSQL and set `DATABASE_URL`.
4. Set the run command:

   ```bash
   /opt/coder server --http-address 0.0.0.0:$PORT --postgres-url $DATABASE_URL --access-url https://<your-koyeb-domain>
   ```

### Option B: Build from this repository

1. Create a Koyeb Service connected to this repository.
2. Set the build method to **Dockerfile** and use the root `Dockerfile`.
3. Attach PostgreSQL and set `DATABASE_URL`.
4. Use the same run command as option A.

Replace `<your-koyeb-domain>` with your public service URL, or set
`CODER_ACCESS_URL` as an environment variable instead.

### Troubleshooting: Access denied to remote registry

Koyeb cannot pull private GHCR images. Fix it one of these ways:

1. **Make the package public (recommended):** Open
   `https://github.com/orgs/EasyDeployDev/packages/container/coder/settings`
   and change visibility to Public.
2. **Add Koyeb registry credentials:** Create a GitHub PAT with `read:packages`,
   then in Koyeb create a registry secret:

   ```json
   {
     "auths": {
       "ghcr.io": {
         "username": "<GITHUB_USERNAME>",
         "password": "<PERSONAL_ACCESS_TOKEN>"
       }
     }
   }
   ```

3. **Use the public upstream image:** Set the image to
   `ghcr.io/coder/coder:latest` and the same run command. This skips the
   EasyDeployDev wrapper but works without registry auth.
4. **Build from git (Option B):** Avoid pulling from GHCR entirely by building
   the root `Dockerfile` from this repository.

## Example templates

Example templates in `examples/templates/` are not bundled into the server
image. After deployment, push templates with the Coder CLI or import them from
the dashboard.
