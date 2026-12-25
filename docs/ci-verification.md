# CI verification status

Status: **PREPARED — NOT EXECUTED**. No remote success, runner registration or artifact is claimed yet.

Approved service/source: `md05_ss05_bai_04@5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`, `restaurant-service/`. Spring Boot 4.1.0; Gradle Wrapper 9.5.1; original toolchain 21. Explicit CI-only Java 17 toolchain/release override in `ci/java17.init.gradle` preserves original build.gradle and source files.

Expected workflow `.github/workflows/ci.yml`: trusted main push only, contents:read, no persisted checkout credentials; requests all of `self-hosted`, `linux`, `x64`, `quickbite-restaurant-ci`. Must positively compare job metadata's runner ID/name with repository registration. Merely configuring runs-on is not verification.

Expected output `build/libs/restaurant-service.jar`, uploaded as `restaurant-service-artifact` (3-day retention). Do not publish a local substitute JAR. Download successful run's exact artifact; inspect manifest, Spring Boot layout, RestaurantServiceApplication.class and Java class major version 61; compare SHA-256 with that same remote run. `bootJar` does not imply tests passed, PostgreSQL integration or runtime deployment.

This document will record actual run URL, commit, job ID/timestamps/labels, JDK/Gradle versions, daemon result, JAR size/hash and artifact ID only after execution.
