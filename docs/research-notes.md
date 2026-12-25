# Official research — 25-12-2026

## References reviewed

| Official reference | Finding applied here |
|---|---|
| [Add runners](https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/add-runners) | Repository owner registers with `config.sh --url REPOSITORY_URL --token TOKEN`; registration token expires after one hour. `run.sh` must connect and listen before deployment is considered operational. |
| [Use in workflow](https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/use-in-a-workflow) | `runs-on` labels are cumulative: every requested label must match an online eligible runner. Default labels include `self-hosted`, OS, architecture. |
| [Apply labels](https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/apply-labels) | `config.sh --labels quickbite-restaurant-ci` adds the dedicated custom label; default labels remain enabled. Label matching is case-insensitive. |
| [Runner reference](https://docs.github.com/en/actions/reference/runners/self-hosted-runners) | Outbound HTTPS connectivity and a supported OS/architecture are required. Persistent runners do not provide a fresh clean machine per job. Disabled automatic updates require timely manual rebuilds; do not keep an old pinned runner online indefinitely. |
| [Remove runners](https://docs.github.com/en/actions/how-tos/manage-runners/self-hosted-runners/remove-runners) | Use repository removal token with `config.sh remove --token TOKEN`; stop the listener, verify API removal, then erase authentication and working state. |
| [Official runner](https://github.com/actions/runner) and [v2.339.1](https://github.com/actions/runner/releases/tag/v2.339.1) | Linux x64 package SHA-256: `54f810059f43463d2caf9d57fec2fc04fab8f57fd207c6d77be57ff7f07ba11f`. Verified against release asset digest and release notes; Dockerfile checks the downloaded archive. |
| [Setup Java](https://github.com/actions/setup-java) | Version 5 uses Node 24 and requires runner >= 2.327.1; selected runner 2.339.1 satisfies this. `distribution: temurin`, `java-version: '17'` sets PATH and JAVA_HOME, but does not itself override a project's Java toolchain. |
| [Bind mounts](https://docs.docker.com/engine/storage/bind-mounts/) | Existing host socket must be bind-mounted, not replaced with a named volume. Bind sources resolve on the daemon host; child Docker containers do not automatically see paths inside the runner container. |
| [Volumes](https://docs.docker.com/engine/storage/volumes/) | Docker-managed named volumes survive container recreation. Work volume targets only `_work`, not the complete runner installation. Authentication is a separate protected volume. |
| [Linux post-install](https://docs.docker.com/engine/install/linux-postinstall/) | Docker group/socket access grants root-level privileges on a rootful Docker host. Supplementary numeric GID must match host socket ownership. Never use chmod 666/777. |
| [Spring Boot 4.1 requirements](https://docs.spring.io/spring-boot/4.1/system-requirements.html) | Java 17 minimum; Gradle 8.14+ and 9.x supported. |
| [Gradle 9.5.1 compatibility](https://docs.gradle.org/9.5.1/userguide/compatibility.html) | Runtime Java 17–26 supported, Java 17 toolchains supported. |

## Source provenance and explicit Java decision

- Approved repository: <https://github.com/ng-trng-phcc/md05_ss05_bai_04>.
- Source commit: `5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`.
- Original service tree: `4dc18be7079bdcdd7bb332070dd5103404501bb5`.
- Local original: `/home/white_ember/Downloads/Backup_OS/DevOps-Lab/md05_ss05_bai_04/restaurant-service/`.
- Local repository remote and HEAD match the approved origin/commit; service has no working-tree modifications.
- Copied tracked build files, wrapper, Java sources, resources and tests using `git archive` at the approved commit. Excluded other services, old GitLab workflow, unrelated Dockerfile, `.git`, builds and caches. Original repository is read-only throughout.
- Original `build.gradle`: Spring Boot **4.1.0**, dependency management **1.1.7**, **Java toolchain 21**, `bootJar.archiveFileName = 'restaurant-service.jar'`.
- Original wrapper: **Gradle 9.5.1**. All four wrapper files preserved.
- **Not silently using Java 21:** original build.gradle remains byte-for-byte unchanged. `ci/java17.init.gradle`, explicitly passed with `-I`, overrides the toolchain for this exercise to 17, sets compiler `--release 17` and asserts actual compiler language version 17. CI separately verifies the Java runtime. No application source or dependency version is altered.
- Dependencies: Spring MVC, validation, JPA/Hibernate, Actuator, Micrometer Prometheus, springdoc OpenAPI 3.0.3, ECS Logback encoder 1.5.0, Lombok annotation processor, PostgreSQL runtime driver, Spring Boot test/JUnit. PostgreSQL is an application runtime dependency, not required for `bootJar`. No database is started; `bootJar` is not a test/runtime deployment claim.
- Preserved application.yml has original public lab fallback DB username/password `quickbite_restaurant`, not a discovered deployment secret. Never use these defaults for a deployed database. No private configuration is copied.

## Image/action compatibility and registration conventions

- Runner application installation: `/opt/actions-runner`; configured `--work _work` => `/opt/actions-runner/_work`.
- Runner runs as UID/GID 10001, with supplementary guest socket GID **988** (measured, recheck every deployment). Root-owned socket remains `660`.
- SS08's Ubuntu base, runtime libraries, official archive checksum verification, Docker CLI and non-root identity are reused. State handling is adapted: executable files stay in the image; dedicated `runner-work` and `runner-auth` volumes hold work and selected authentication files separately.
- `REPO_URL`, `RUNNER_NAME`, `RUNNER_LABELS`, `RUNNER_WORKDIR` are **our entrypoint's conventions**, not an official environment-based registration API. Entrypoint validates them and invokes official `config.sh` flags. Work directory is deliberately restricted to `_work` to match Compose.
- Registration/removal tokens are read from stdin by a one-off non-root container. They are never Docker environment entries, build arguments, image layers, Compose secrets committed to Git, or persistent `.env` values. Official `config.sh` necessarily receives a short-lived token; it is only exposed transiently to the isolated guest's trusted process boundary.
- Pinned action commits: checkout `d23441a48e516b6c34aea4fa41551a30e30af803` (v6), setup-java `b6effb05e454b25005698d916606bdc6ffcbf961` (v5), upload-artifact `cf430e030ddbb5b0abf93d22962f4752f3646cd9` (v7). Exact official action.yml files reviewed; all use Node 24, supported by runner 2.339.1. No floating action tag is executed.
- No optional GitHub dependency cache is enabled. `_work/_tool` may retain tools; default `$HOME/.gradle` is outside `_work` and is not preserved on recreation. No measured cache speedup is claimed.

## Trust boundary

Only trusted main pushes, contents:read token, checkout credentials not persisted, private repository while runner is registered. No PR trigger, public-fork execution, privileged mode, nested dockerd, TCP daemon or physical workstation socket. Rootful DooD remains root-equivalent on the guest despite non-root runner UID. Before publishing, complete final HEAD CI, deregister, remove authentication and work volumes, audit Git/history/assets and then use supported `gh repo edit --visibility public --accept-visibility-change-consequences`. Future pushes require a newly registered runner after restoring appropriate repository access restrictions.
