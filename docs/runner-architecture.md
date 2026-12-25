# Runner architecture

```text
Trusted GitHub main push (PRIVATE during registration)
  -> labels: self-hosted + linux + x64 + quickbite-restaurant-ci
  -> quickbite-restaurant-ss07-bai04 (repository-scoped)
  -> non-root runner container rikkei-ss07-bai04-runner
       /opt/actions-runner             official runner 2.339.1 in image
       /opt/actions-runner/_work       rikkei-ss07-bai04_runner-work
       /runner-auth                   rikkei-ss07-bai04_runner-auth (0700)
       /var/run/docker.sock ---------- bind ----------+
                                                    |
  Ubuntu guest rikkei-ci-runner <--- rootful dockerd -+
  10.0.2.15, SSH via workstation 127.0.0.1:2228 only
```

## Reuse and isolation

SS08 Exercise 01 completed real legacy failure/fixed-DooD CI and retained its user-owned QEMU/KVM VM, SSH alias, Docker installation and runner image. Reuse its Ubuntu base, runner version/checksum, dependency installation, UID 10001, socket-GID approach and official config/remove lifecycle. Do not reuse prior registration or credentials. Existing SS08 runner list was empty at preflight. Compose project, container, image, registration, label and volumes are unique to this assignment.

Guest observed: Ubuntu 24.04, 2 vCPU, 2 GiB RAM, 19 GiB root filesystem (~12 GiB free initially), Docker Engine 29.10.2, Compose v5.8.1. It is not a libvirt-managed domain; absence from `virsh list` does not mean missing infrastructure. `rikkei-staging` remains shut off and untouched. No new VM, resource allocation, workstation package/service or desktop config changes.

At preflight, another SS08 Exercise 02 process was using this guest for image extraction/runtime inspection. Deployment was deferred until that process ended. The dedicated runner was then deployed only after the guest showed no active competing Docker/Gradle/runner process.

Implementation verification: the repository API reported runner ID `2`, name `quickbite-restaurant-ss07-bai04`, status `online`, `busy=false`, labels `self-hosted`, `Linux`, `X64`, `quickbite-restaurant-ci`. The successful job metadata independently returned `runner_id=2` and the same name.

## Two different volume purposes — why not the same configuration?

**Socket bind mount** maps the *existing Unix socket inode* from the isolated Docker host into the runner. It is a communication endpoint to the host daemon, not build-data storage. A named volume at this path cannot provide that endpoint. `create_host_path: false` fails safely if it is missing. Numeric supplementary group 988 matches measured host ownership `root:docker 660`, without changing global permissions. There are no published ports or privileged containers.

**Work named volume** is Docker-managed durable filesystem data at the configured actual `_work` directory. It preserves work files and `_tool` across container recreation without binding an arbitrary workstation path or hiding runner binaries. Persistent does not mean trusted or automatically clean. Checkout can clean repo files; stale files outside checkout can survive. Our persistence marker lives outside the repository and is removed after checking.

**Authentication named volume** is separate from build data; mode 0700, files 0600, UID 10001. Only `.runner`, `.credentials`, `.credentials_rsaparams`, `.env`, `.path` are copied there and restored at startup. No token is stored there intentionally. It is erased on deregistration/down --volumes; no empty mount over the installation root.

## Cache limitations and Docker paths

Gradle's default dependency cache is `$HOME/.gradle`, not `_work`. No separate Gradle cache volume is implemented or benchmarked. Container recreation therefore need not retain dependencies, while normal consecutive jobs may reuse the same writable container layer. `clean bootJar` removes stale application build outputs every run. Self-hosted runners are not equivalent to fresh GitHub-hosted VMs.

DooD child-container bind-mount paths are interpreted on the Ubuntu daemon host. A path existing only inside `/opt/actions-runner/_work` does not automatically exist at the same host path. This workflow builds directly in the runner and does not rely on child-container workspace mounts.

## Security

Rootful Docker API access is effectively guest root, even for a non-root runner. VM isolation limits the blast radius but cannot safely isolate concurrent untrusted socket-enabled jobs from each other. No host filesystem sharing/SSH agent forwarding. Registration exists only during trusted private-repository testing. Stop/deregister after final HEAD success, delete assignment-specific state/work volumes, audit publication, then make public. Keep the VM and unrelated images/repositories intact.
