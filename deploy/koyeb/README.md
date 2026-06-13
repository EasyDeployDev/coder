# Deploy Coder on Koyeb

Koyeb's default Go buildpack uses an older Heroku builder that does not include
Go 1.26.2, which the main Coder repository requires. Build from the root
`Dockerfile` instead. It wraps the official pre-built image, matching the
approach used for [Heroku](https://github.com/coder/packages/blob/main/heroku/README.md)
and [Render](https://github.com/coder/packages/blob/main/render/README.md).

## Deploy

1. Create a Koyeb Service connected to this repository.
2. Set the build method to **Dockerfile** and use the root `Dockerfile`.
3. Attach a PostgreSQL database and set `DATABASE_URL`.
4. Set the run command:

   ```bash
   /opt/coder server --http-address 0.0.0.0:$PORT --postgres-url $DATABASE_URL --access-url https://<your-koyeb-domain>
   ```

5. Replace `<your-koyeb-domain>` with your public service URL, or set
   `CODER_ACCESS_URL` as an environment variable instead.

## Example templates

Example templates in `examples/templates/` are not bundled into the server
image. After deployment, push templates with the Coder CLI or import them from
the dashboard.
