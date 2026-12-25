# CI verification status

Status: **IMPLEMENTATION RUN VERIFIED**. This tracked report deliberately records the successful implementation run. The final submission commit's run URL, artifact and cleanup results are recorded in the [tagged Release notes](https://github.com/ng-trng-phcc/md05_ss07_bai_04/releases/tag/ss07-bai-04), after final HEAD verification, without a circular evidence-commit sequence.

Approved service/source: `md05_ss05_bai_04@5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`, `restaurant-service/`. Spring Boot 4.1.0; Gradle Wrapper 9.5.1; original toolchain 21. Explicit CI-only Java 17 toolchain/release override in `ci/java17.init.gradle` preserves original build.gradle and source files.

Expected workflow `.github/workflows/ci.yml`: trusted main push only, contents:read, no persisted checkout credentials; requests all of `self-hosted`, `linux`, `x64`, `quickbite-restaurant-ci`. Must positively compare job metadata's runner ID/name with repository registration. Merely configuring runs-on is not verification.

Expected output `build/libs/restaurant-service.jar`, uploaded as `restaurant-service-artifact` (3-day retention). Do not publish a local substitute JAR. Download successful run's exact artifact; inspect manifest, Spring Boot layout, RestaurantServiceApplication.class and Java class major version 61; compare SHA-256 with that same remote run. `bootJar` does not imply tests passed, PostgreSQL integration or runtime deployment.

The values below come from completed remote execution, not local substitute builds. Screenshots may show this implementation run, as permitted by the assignment. Release assets contain the JAR downloaded from the **final HEAD** run, not this earlier JAR.

## Implementation run — verified facts

- Run: [51790274930](https://github.com/ng-trng-phcc/md05_ss07_bai_04/actions/runs/51790274930)
- Commit: `9284159ed1287dc6b6400fecf946a5047d3d20bf`
- Workflow/job: `Restaurant Service Self-hosted CI` / `160109782363` / `Build Restaurant Service`
- Run status/conclusion: completed / success.
- Job timestamps: `2026-12-25T13:11:06Z` → `2026-12-25T13:14:35Z`.
- Job metadata: `runner_id=2`, `runner_name=quickbite-restaurant-ss07-bai04`, requested labels `self-hosted`, `linux`, `x64`, `quickbite-restaurant-ci`; all 10 primary steps concluded success.
- Runner identity logs: `RUNNER_NAME=quickbite-restaurant-ss07-bai04`, `RUNNER_OS=Linux`, `RUNNER_ARCH=X64`.
- Docker logs: Docker Engine/Server `29.10.2`, guest name `rikkei-ci-runner`, architecture `x86_64`, ID `256fb1a1-4360-48eb-8958-13a79a2ccb94`; `docker info` succeeded inside the CI job.
- Java logs: Eclipse Temurin `17.0.21.1`, Java specification version 17.
- Gradle logs: `Gradle 9.5.1`, launcher/daemon JVM 17.0.21.1.
- Build: `./gradlew --no-daemon --max-workers=2 -I ci/java17.init.gradle clean bootJar`; `BUILD SUCCESSFUL in 2m 7s`.
- Executable JAR: `restaurant-service.jar`, remote file size `60M` (exact remote artifact JAR byte size `62,542,716`), remote build SHA-256 `80595d7402091a60114a374f941c75c5745625d8cb863bf3746e77e1e2ced18a`.
- Artifact: `restaurant-service-artifact`, artifact ID `17850477202`, upload archive size `56,326,562` bytes, upload digest `9d2049f965ed6135403e5c424a318f45ee3d795c7b70e7d6896c6b48c113a4bf`.
- Artifact URL: <https://github.com/ng-trng-phcc/md05_ss07_bai_04/actions/runs/51790274930/artifacts/17850477202>.
- Downloaded artifact validation: fresh `gh run download` produced a 62,542,716-byte JAR; SHA-256 `80595d7402091a60114a374f941c75c5745625d8cb863bf3746e77e1e2ced18a` exactly matches the hash printed by the same remote run. ZIP/JAR is valid; manifest present; `BOOT-INF/classes/com/quickbite/restaurant_service/RestaurantServiceApplication.class` present; 101 `BOOT-INF/lib/` entries; 258 total entries.

## Workspace persistence and Idle UI

- Before recreation: API runner ID 2, online, busy:false; no queued/in-progress assignment job.
- Marker `/opt/actions-runner/_work/ss07-bai04-persistence-check.txt` was created **outside** any checked-out repository; it contained only the assignment ID and volume name.
- `docker compose up -d --force-recreate runner` recreated the idle container. The marker survived and the container still reached daemon ID `256fb1a1-4360-48eb-8958-13a79a2ccb94`; marker was removed immediately afterward.
- GitHub Settings → Actions → Runners was opened using an existing authenticated browser session; screenshot `03_registered_runner_idle.png` shows actual Idle status, runner name and all labels. No registration token or credential was shown.
- Runner installation `/opt/actions-runner`; actual work path `/opt/actions-runner/_work`; volume `rikkei-ss07-bai04_runner-work`; authentication is separate at `/runner-auth`.
- JAR CRC validation passed; main application class major version **61**, manifest `Build-Jdk-Spec: 17`, Spring Boot version **4.1.0**. This provides independent proof that compilation used Java 17 rather than merely configuring a Java 17 launcher.
