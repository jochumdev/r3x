# `garmcontainer`

Runs [GARM](https://github.com/cloudbase/garm) as a control plane for GitHub
Actions runners. GARM itself only needs credentials for the Incus API it drives
(`garm-provider-incus`); the runners are created as Incus containers or virtual
machines on that remote Incus server, so no container runtime is installed
locally.

## Host settings

The host's `settings.json` selects the template and carries the GARM
configuration:

```json
{
  "template": "garmcontainer",
  "garm": {
    "url": "https://w2020:8443",
    "client_certificate": "/etc/garm/w2020.crt",
    "client_key": "/etc/garm/w2020.key",
    "tls_server_certificate": "/etc/garm/w2020-server.crt",
    "projects": ["ic-runners"],
    "instance_type": "container",
    "include_default_profile": false
  }
}
```

`url`, `client_certificate`, `client_key` and `projects` are required. The
Incus keys, `projects` and the provider options below are rendered into one
`garm-provider-incus` config per project; the remaining keys configure GARM
itself:

| Key                       | Default                                   | Description                                                       |
| ------------------------- | ----------------------------------------- | ----------------------------------------------------------------- |
| `tls_server_certificate`  | —                                         | Incus API certificate, required for the self-signed Incus default |
| `tls_ca`                  | —                                         | CA bundle when Incus runs in PKI mode                             |
| `projects`                | —                                         | Incus projects that may host runners, one GARM provider each       |
| `instance_type`           | `container`                               | `container` or `virtual-machine`                                  |
| `include_default_profile` | `false`                                   | Add the `default` profile on top of the pool flavor profile       |
| `secure_boot`             | `false`                                   | Secure boot for runner virtual machines                           |
| `image_remotes`           | `images` (linuxcontainers.org)            | Incus image remotes available to the provider                     |
| `apiserver_bind`          | `0.0.0.0`                                 | Address the GARM API binds to                                     |
| `apiserver_port`          | `9997`                                    | Port the GARM API listens on (opened in the firewall)             |
| `callback_url`            | `http://<host>.<domain>:<apiserver_port>` | URL runners report to                                             |
| `webui`                   | `true`                                    | Serve the GARM web UI on the API port                             |

## Incus credentials

GARM authenticates against the Incus API with a client certificate that is
trusted by that server, and it has to be able to verify the server certificate.

1. Create a client key and certificate:

   ```bash
   nix-shell -p libressl --run 'openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:secp384r1 -sha384 \
     -nodes -keyout w2020.key -out w2020.crt -days 3650 \
     -subj "/CN=garm01" -addext "extendedKeyUsage=clientAuth"'
   ```

   Certificate and key must stay together: replacing `garm_key` without the
   matching `garm_cert` (or vice versa) breaks authentication.

2. Trust the certificate on the Incus server, restricted to the project the
   runners live in. The project has to exist beforehand, with the profiles used
   as pool flavors:

   ```bash
   incus project create ic-runners
   incus config trust add-certificate w2020.crt \
     --restricted --projects ic-runners --description garm01
   ```

3. Fetch the server certificate and check its subject alternative names. The
   host name used in `url` must be one of them, and the certificate itself is
   needed for `tls_server_certificate`, since Incus is self-signed by default:

   ```bash
   nix-shell -p libressl --run 'openssl s_client -connect w2020:8443 </dev/null 2>/dev/null \
     | openssl x509 > w2020-server.crt'
   ```

   A fresh Incus install only lists its host name (for example
   `DNS:w2020`), neither the domain nor the IP address. Use exactly that name
   in `url` (`https://w2020:8443`) or reissue the server certificate with the
   additional SANs; otherwise the provider fails with `certificate is valid for
w2020, not ...` and, without `tls_server_certificate`, with `certificate
signed by unknown authority`.

4. Store the credentials as host secrets and build the host's secret cache:

   ```bash
   cat w2020.key | vaultix-edit home regions/home/hosts/garm01/secrets/garm_key.age
   cat w2020.crt | vaultix-edit home regions/home/hosts/garm01/secrets/garm_cert.age
   cat w2020-server.crt | vaultix-edit home regions/home/hosts/garm01/secrets/garm_server_cert.age
   git add -A
   direnv reload
   vaultix-renc home
   ```

   The age files live in the host directory, `regions/<region>/hosts/<host>/secrets/`:

   | Secret file                    | Linked to                     |
   | ------------------------------ | ----------------------------- |
   | `secrets/garm_cert.age`        | `client_certificate` path     |
   | `secrets/garm_key.age`         | `client_key` path             |
   | `secrets/garm_server_cert.age` | `tls_server_certificate` path |

   The secrets are decrypted into tmpfs and symlinked to the configured
   `/etc/garm/...` paths, readable by the `garm` service group. Until the age
   files exist, the plain files are expected under `/persist/etc/garm/` with
   the same names.

## State

Data that has to survive a container redeploy lives on the persistent volume:

| Path                                   | Content                                                      |
| -------------------------------------- | ------------------------------------------------------------ |
| `/persist/lib/garm/garm.db`            | GARM SQLite database (credentials, pools, entities)          |
| `/persist/etc/garm/garm-jwt-secret`    | JWT secret, generated on first boot                          |
| `/persist/etc/garm/garm-db-passphrase` | Database passphrase (32 characters), generated on first boot |

`garm-jwt-secret` and `garm-db-passphrase` are generated once by
`garm-secrets.service`; losing them invalidates runner tokens or the encrypted
secrets in the database, so keep them with `garm.db`.

## Deploy and first steps

```bash
just deploy home garm01
```

The first `garm-cli init` creates the administrative user and stores a JWT for
the new manager in the garm-cli configuration of whoever runs it, so run the
remaining commands as that user:

```bash
garm-cli init --name garm --url http://10.90.190.82:9997 \
  --username <username> --email <email> --password '<strong password>'
```

The prompts can be answered interactively instead (username, email, password,
password confirmation). The API enforces an alphanumeric username of at most
64 characters, a valid email address and a password with a zxcvbn score of 4;
weaker passwords are rejected with `password is too weak`.

Then register a forge credential, an entity and a runner pool:

```bash
garm-cli github credentials add --name github --auth-type pat \
  --pat-oauth-token <PAT> --endpoint github.com

garm-cli repo add --owner <owner> --name <repo> --credentials github \
  --random-webhook-secret --install-webhook

garm-cli repo list   # note the repository ID
```

`--install-webhook` requires a PAT with webhook management permissions and
registers the controller's webhook URL with the forge.

Pools reference a provider flavor, which for Incus is a profile in the
configured project. With `include_default_profile = false` that profile has to
provide the root disk and the network interface itself:

```bash
incus --project ic-runners profile create small
incus --project ic-runners profile device add small root disk path=/ pool=default
incus --project ic-runners profile device add small eth0 nic network=incusbr0
```

```bash
garm-cli pool add --repo <repo-id> --enabled --provider-name ic-runners \
  --flavor small --image images:ubuntu/24.04/cloud \
  --max-runners 5 --min-idle-runners 1 \
  --os-arch amd64 --os-type linux --tags incus,ubuntu

garm-cli runner list --repo <repo-id>
```

Runner images must be `/cloud` variants, as cloud-init bootstraps the runner,
and the flavor must match an existing profile in the project, otherwise
instance creation fails.

### Per-project runners

GARM has no concept of Incus projects: runner instances are created per
*provider*, and a provider is bound to a single Incus project. Project
isolation is therefore expressed as one provider per project:

```json
"garm": {
  "url": "https://<incus-host>:8443",
  "client_certificate": "/etc/garm/<host>.crt",
  "client_key": "/etc/garm/<host>.key",
  "tls_server_certificate": "/etc/garm/<host>-server.crt",
  "projects": ["ic-runners", "ic-daily-dev01-develop"]
}
```

Each entry renders a separate `garm-provider-incus-<project>.toml` and a
`[[provider]]` block named after the project, so `garm-cli provider list`
shows one provider per project:

```bash
garm-cli provider list
```

Pools are created per entity and per provider, so the same repository can run
jobs in different projects. Each project needs its own copy of the profile used
as pool flavor, and the instance is created in the project of the provider:

```bash
for project in ic-runners ic-daily-dev01-develop; do
  incus --project "$project" profile create small
  incus --project "$project" profile device add small root disk path=/ pool=default
  incus --project "$project" profile device add small eth0 nic network=incusbr0
done

# Preferred project for the repo
garm-cli pool add --repo <repo-id> --enabled --provider-name ic-runners \
  --flavor small --image images:ubuntu/24.04/cloud --priority 10 \
  --max-runners 5 --min-idle-runners 1 \
  --os-arch amd64 --os-type linux --tags incus,ubuntu

# Overflow project, used when the first pool is exhausted
garm-cli pool add --repo <repo-id> --enabled --provider-name ic-daily-dev01-develop \
  --flavor small --image images:ubuntu/24.04/cloud --priority 1 \
  --max-runners 5 --min-idle-runners 0 \
  --os-arch amd64 --os-type linux --tags incus,ubuntu
```

`--priority` orders pools that match the same `--tags` (highest first), so jobs
land in the preferred project while it still has capacity. Granting a project
to the Incus client certificate (`--restricted --projects ...`) is not enough
on its own; the project must also exist, and provider names are referenced by
pools, so renaming a project entry in `settings.json` breaks its pools.

### Scale sets

GARM can also manage GitHub Actions runner scale sets instead of webhook-driven
pools. Both are supported; the difference is how GitHub tells GARM that a job
is waiting:

| | Pools | Scale sets |
| --- | --- | --- |
| Job delivery | `workflow_job` webhooks (push) | GitHub message queue (HTTP long poll) |
| Webhook endpoint | Required, reachable from GitHub | Not needed |
| Scheduling | GARM matches labels to pools | GitHub picks the scale set |
| Runner groups | Limited | Full support |
| Missed events | Lost if GARM is down | Queued until GARM reconnects |
| Routing in workflows | `runs-on: [tags]` | `runs-on: <scale-set-name>` (+ labels) |

Scale sets are GitHub-only (GHES 3.10+); Gitea stays on pools. They use the
same providers, so per-project isolation works identically — the scale set
just names one provider:

```bash
garm-cli scaleset add \
  --repo <repo-id> \
  --provider-name ic-runners \
  --name ic-runners-ubuntu \
  --image images:ubuntu/24.04/cloud \
  --flavor small \
  --enabled \
  --min-idle-runners 0 \
  --max-runners 20 \
  --labels ubuntu,incus
```

`--name` must be unique within the runner group and is what workflows target
with `runs-on: ic-runners-ubuntu`. Labels can only be set at creation time, so
changing them means delete and re-create:

```bash
garm-cli scaleset list --repo <repo-id>
garm-cli scaleset runner list <scale-set-id>
garm-cli scaleset runner rotate <scale-set-id>
garm-cli scaleset update <scale-set-id> --max-runners 10
garm-cli scaleset delete <scale-set-id>
```

With scale sets the job-delivery side needs no inbound connectivity: GARM
long-polls GitHub, so no public webhook and no reverse proxy are required for
scheduling. Pool-based entities still need the webhook path described below.

### Reachability

For pools, runners fetch their metadata from `callback_url` and the forge
delivers webhooks to the controller URL, so both have to be reachable from
outside the container. If `garm01` is only reachable on the internal Incus
bridge, front the API with a reverse proxy and point the controller at it:

```bash
garm-cli controller update \
  --callback-url https://<garm-public>/api/v1/callbacks \
  --webhook-url https://<garm-public>/webhooks \
  --metadata-url https://<garm-public>/api/v1/metadata \
  --agent-url https://<garm-public>/agent
```

Without such an endpoint, create the repository without `--install-webhook` and
register the webhook manually once the URL exists.

### Troubleshooting

`garm.service` fails in a pre-start script with a path starting with the
credential hash (for example `.../garm-pre-start: line 5:
/9d6597c9...>`): systemd could not create the credentials directory, so
`$CREDENTIALS_DIRECTORY` is empty. This happens inside containers whose `/run`
has private mount propagation, see
[nixpkgs#157449](https://github.com/NixOS/nixpkgs/issues/157449); the template
sets `boot.specialFileSystems."/run".options = [ "rshared" ]` for it. On a
running host, `findmnt -no PROPAGATION /run` shows `private` in that case, and
`mount --make-rshared /run` followed by `systemctl restart garm` is a
temporary fix until the next reboot.
