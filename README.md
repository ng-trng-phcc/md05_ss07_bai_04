# Rikkei DevOps — Module 05 / Session 07 / Exercise 04

## Self-hosted GitHub Actions Runner và Restaurant Service CI

> Bản này sử dụng **QuickBite restaurant-service thật** từ SS05 và chạy `bootJar` trên runner repository-scoped trong VM Ubuntu tách biệt. Evidence trong Git ghi lại implementation run thành công. URL run **final HEAD**, JAR cuối và kết quả deregistration/PUBLIC được xác nhận trong [Release `ss07-bai-04`](https://github.com/ng-trng-phcc/md05_ss07_bai_04/releases/tag/ss07-bai-04), tránh vòng lặp commit bằng chứng.

## 1. Mục tiêu

- Tái sử dụng runner container, VM và Docker-outside-of-Docker (DooD) đã kiểm chứng ở [SS08 Exercise 01](https://github.com/ng-trng-phcc/md05_ss08_bai_01).
- Đăng ký runner **chỉ cho repository này**, với tên `quickbite-restaurant-ss07-bai04` và label `quickbite-restaurant-ci`.
- Kiểm tra Docker daemon guest, persistent runner work volume và Gradle Wrapper.
- Chạy `restaurant-service` bằng **Java 17**, tạo executable JAR `restaurant-service.jar` và upload artifact.
- Dừng, deregister và xóa authentication/work volumes trước khi đổi repository thành PUBLIC.

## 2. Source được phê duyệt

- Repository gốc: <https://github.com/ng-trng-phcc/md05_ss05_bai_04>
- Source commit: `5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`
- Local source: `/home/white_ember/Downloads/Backup_OS/DevOps-Lab/md05_ss05_bai_04/restaurant-service/`
- Bản sao trong repository này chứa build files, wrapper, `src`, resources và tests của service; không chép `.git`, build outputs, caches, secrets hay service khác.
- `build.gradle` gốc giữ nguyên: Spring Boot `4.1.0`, Gradle Wrapper `9.5.1`, `bootJar` filename `restaurant-service.jar`, toolchain gốc **Java 21**.
- Vì exercise bắt buộc Java 17, workflow dùng `ci/java17.init.gradle` như một **CI-only override**: đặt toolchain và `--release` thành 17 rồi assert compiler thực tế là 17. Không sửa business logic, source hoặc build.gradle gốc. Spring Boot 4.1 yêu cầu tối thiểu Java 17; Gradle 9.5.1 hỗ trợ chạy bằng Java 17 và Java 17 toolchain.

## 3. Hạ tầng tái sử dụng

- VM: `rikkei-ci-runner` — Ubuntu 24.04, user-owned QEMU/KVM, SSH alias `rikkei-ci-runner`, guest IP quan sát được `10.0.2.15`, host forwarding chỉ `127.0.0.1:2228`.
- Docker Engine: `29.10.2`; Compose: `v5.8.1`; socket: `root:docker`, mode `660`, numeric GID `988` tại preflight.
- Không sử dụng `rikkei-staging`, không mount socket của workstation, không mở Docker TCP, không chạy nested `dockerd`, không bật `privileged`.
- SS08 image pattern được reuse: Ubuntu base pin, official Actions Runner archive `2.339.1`, SHA-256 kiểm tra, Docker CLI, user non-root UID/GID `10001`, scripts dùng `config.sh` chính thức.

## 4. Kiến trúc runner

`docker-compose.yml` tạo project `rikkei-ss07-bai04`, container `rikkei-ss07-bai04-runner`, image `rikkei-ss07-bai04-runner:1.0`:

- `/var/run/docker.sock` là **bind mount** tới Unix socket của Docker daemon trên Ubuntu guest. Nó là endpoint giao tiếp, không phải thư mục dữ liệu; vì vậy không thể thay bằng named volume.
- `runner-work` là **named volume** gắn đúng `/opt/actions-runner/_work`, là working directory thực tế sau `config.sh --work _work`. Nó giữ file work/tool cache giữa các lần recreate mà không che khuất executable trong `/opt/actions-runner`.
- `runner-auth` là named volume riêng, mode 0700/0600, chứa state đăng ký đã chọn (`.runner`, `.credentials*`, `.env`, `.path`) để listener khởi động lại. Token registration/removal không được lưu trong image, Compose env, Git hoặc volume.
- Hai cấu hình volume khác nhau vì socket là IPC endpoint của **daemon host**, còn work volume là filesystem state của **runner container**. Child Docker bind mounts cũng resolve trên daemon host.
- Gradle dependency cache mặc định nằm ở `$HOME/.gradle`, không tự động nằm trong `_work`; repository này không tuyên bố có persistent Gradle cache hay speed-up đo được. Runner persistent không phải môi trường sạch như GitHub-hosted VM.

## 5. Đăng ký repository-scoped

`scripts/register-runner.sh` chỉ chạy trên VM được kiểm tra hostname `rikkei-ci-runner`. Script lấy token ngắn hạn qua stdin và gọi entrypoint `register`, entrypoint mới gọi:

```bash
./config.sh \
  --unattended \
  --url https://github.com/ng-trng-phcc/md05_ss07_bai_04 \
  --token "$RUNNER_TOKEN" \
  --name quickbite-restaurant-ss07-bai04 \
  --labels quickbite-restaurant-ci \
  --work _work \
  --disableupdate
```

`RUNNER_NAME`, `REPO_URL`, `RUNNER_LABELS`, `RUNNER_WORKDIR` chỉ là convention của entrypoint này; official runner chỉ hiểu flags của `config.sh`. Token được cấp riêng bằng API repository:

```bash
gh api --method POST \
  repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners/registration-token --jq .token
```

Trong lúc runner có quyền Docker, repository phải PRIVATE. Gh auth của workstation chỉ dùng để lấy token registration/removal ngắn hạn qua API; không chuyển PAT/SSH private key vào guest. Runtime runner sử dụng credential do official `config.sh` tạo, tách khỏi work volume. Token CI do GitHub cấp cho từng job chỉ có `contents: read`; checkout không lưu credential. Workflow chỉ nghe `push` vào `main`, không có `pull_request_target` hoặc execution từ fork/untrusted PR.

## 6. Compose đầy đủ

File [docker-compose.yml](docker-compose.yml) đầy đủ:

<!-- COMPOSE-START -->
```yaml
name: rikkei-ss07-bai04

services:
  runner:
    build:
      context: ./runner
    image: rikkei-ss07-bai04-runner:1.0
    container_name: rikkei-ss07-bai04-runner
    init: true
    stop_grace_period: 60s
    environment:
      REPO_URL: "${REPO_URL:?Set REPO_URL}"
      RUNNER_NAME: "${RUNNER_NAME:?Set RUNNER_NAME}"
      RUNNER_LABELS: "${RUNNER_LABELS:?Set RUNNER_LABELS}"
      RUNNER_WORKDIR: "${RUNNER_WORKDIR:-_work}"
      RUNNER_MANUALLY_TRAP_SIG: "1"
    group_add:
      - "${DOCKER_SOCKET_GID:?Set actual isolated host socket GID}"
    volumes:
      - type: bind
        source: /var/run/docker.sock
        target: /var/run/docker.sock
        bind:
          create_host_path: false
      - runner-work:/opt/actions-runner/_work
      - runner-auth:/runner-auth
    restart: unless-stopped

volumes:
  runner-work:
  runner-auth:
```
<!-- COMPOSE-END -->

Các identifiers bắt buộc:

```text
project:       rikkei-ss07-bai04
container:     rikkei-ss07-bai04-runner
image:         rikkei-ss07-bai04-runner:1.0
runner:        quickbite-restaurant-ss07-bai04
custom label:  quickbite-restaurant-ci
work volume:   rikkei-ss07-bai04_runner-work
```

## 7. Workflow đầy đủ

File [`.github/workflows/ci.yml`](.github/workflows/ci.yml) đầy đủ:

<!-- WORKFLOW-START -->
```yaml
name: Restaurant Service Self-hosted CI

on:
  push:
    branches:
      - main

permissions:
  contents: read

concurrency:
  group: restaurant-self-hosted-main
  cancel-in-progress: false

jobs:
  build:
    name: Build Restaurant Service
    runs-on: [self-hosted, linux, x64, quickbite-restaurant-ci]
    timeout-minutes: 20
    defaults:
      run:
        shell: bash --noprofile --norc -euo pipefail {0}
    steps:
      - name: Checkout code
        uses: actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803 # v6
        with:
          persist-credentials: false

      - name: Verify runner identity
        run: |
          echo "Runner: $RUNNER_NAME"
          echo "OS: $RUNNER_OS"
          echo "Architecture: $RUNNER_ARCH"
          test "$RUNNER_NAME" = quickbite-restaurant-ss07-bai04
          test "$RUNNER_OS" = Linux
          test "$RUNNER_ARCH" = X64
          hostname
          whoami
          id
          test -w /opt/actions-runner/_work

      - name: Verify Docker daemon access
        run: docker info

      - name: Setup Java JDK 17
        uses: actions/setup-java@b6effb05e454b25005698d916606bdc6ffcbf961 # v5
        with:
          java-version: '17'
          distribution: temurin

      - name: Grant Gradle Wrapper permission
        run: chmod +x ./gradlew

      - name: Verify Java and Gradle
        run: |
          java -version
          test "$(java -XshowSettings:properties -version 2>&1 | awk '/java.specification.version =/{print $3}')" = 17
          ./gradlew --version

      - name: Build Restaurant Service
        # 2 vCPU / 2 GiB reused guest. Preserve original build; explicit JDK 17 override.
        run: ./gradlew --no-daemon --max-workers=2 -I ci/java17.init.gradle clean bootJar

      - name: Verify generated JAR
        run: |
          ls -lh build/libs/
          test -s build/libs/restaurant-service.jar
          jar tf build/libs/restaurant-service.jar > "$RUNNER_TEMP/restaurant-jar-entries.txt"
          grep -Fx 'BOOT-INF/classes/com/quickbite/restaurant_service/RestaurantServiceApplication.class' "$RUNNER_TEMP/restaurant-jar-entries.txt"
          unzip -p build/libs/restaurant-service.jar META-INF/MANIFEST.MF
          sha256sum build/libs/restaurant-service.jar

      - name: Upload Artifact
        uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7
        with:
          name: restaurant-service-artifact
          path: build/libs/restaurant-service.jar
          retention-days: 3
          if-no-files-found: error
```
<!-- WORKFLOW-END -->

Các điểm chính:

- `runs-on`: `self-hosted`, `linux`, `x64`, `quickbite-restaurant-ci` — tất cả labels phải match cùng một runner.
- `actions/checkout`, `actions/setup-java`, `actions/upload-artifact` pin theo commit SHA đã kiểm tra; runner `2.339.1` đáp ứng Node 24 yêu cầu của các action versions đã chọn.
- `persist-credentials: false`.
- `docker info` thực thi trong job, sau đó setup Temurin Java 17.
- `chmod +x ./gradlew`, kiểm tra Java/Gradle, rồi `./gradlew --no-daemon --max-workers=2 -I ci/java17.init.gradle clean bootJar` để phù hợp guest 2 vCPU/2 GiB.
- Kiểm tra `BOOT-INF/classes/.../RestaurantServiceApplication.class`, SHA-256, upload `restaurant-service-artifact` retention 3 ngày.

## 8. Kết quả CI và artifact

| Hạng mục | Giá trị thực tế |
|---|---|
| Implementation HEAD | `9284159ed1287dc6b6400fecf946a5047d3d20bf` |
| Implementation workflow run | [51790274930](https://github.com/ng-trng-phcc/md05_ss07_bai_04/actions/runs/51790274930) — success |
| Runner ID/name từ job metadata | `2` / `quickbite-restaurant-ss07-bai04` |
| Requested labels / job conclusion | `self-hosted`, `linux`, `x64`, `quickbite-restaurant-ci` / success |
| Java / Gradle | Temurin `17.0.21.1` / `9.5.1` |
| Docker daemon result | `docker info` success; Engine `29.10.2`; guest ID `256fb1a1-4360-48eb-8958-13a79a2ccb94` |
| Artifact ID/name | `17850477202` / `restaurant-service-artifact` |
| JAR / size | `restaurant-service.jar` / `62,542,716` bytes |
| Remote JAR SHA-256 | `80595d7402091a60114a374f941c75c5745625d8cb863bf3746e77e1e2ced18a` |
| Downloaded JAR SHA-256 | `80595d7402091a60114a374f941c75c5745625d8cb863bf3746e77e1e2ced18a` (matches remote) |

Không coi `runs-on` là proof. Proof bắt buộc lấy từ `gh api .../actions/runs/RUN_ID/jobs`, so sánh runner ID/name thật với repository Settings → Actions → Runners và download artifact từ **chính run đó**.

Runner ID **2** đã online/Idle trên GitHub trước push. Job API trả về đúng runner ID/name này và 4 labels yêu cầu. `self-hosted` chọn runner tự quản lý; `linux` giới hạn hệ điều hành; `x64` giới hạn kiến trúc; `quickbite-restaurant-ci` giới hạn label riêng của bài. Không dùng `ubuntu-latest`, fallback GitHub-hosted hoặc `continue-on-error`.

Volume `_work` đã được kiểm tra thực tế: marker ngoài checkout còn tồn tại sau `--force-recreate`; registration được phục hồi từ auth volume; marker đã xóa. Compile log in `Verified CI compiler: 17`; manifest ghi `Build-Jdk-Spec: 17`; class major **61**. `bootJar` không chạy test suite và không chứng minh runtime/database integration; PostgreSQL không được khởi động cho bài này.

## 9. Evidence

Sau khi có runtime thật, mười ảnh được đặt tại [`homework/session_07/exercise_04/`](homework/session_07/exercise_04/), cùng `SHA256SUMS`:

1. `01_runner_docker_compose.png`
2. `02_runner_container_running.png`
3. `03_registered_runner_idle.png`
4. `04_runner_docker_access.png`
5. `05_runner_workspace_volume.png`
6. `06_self_hosted_ci_workflow.png`
7. `07_github_actions_success.png`
8. `08_runner_label_routing_verified.png`
9. `09_restaurant_service_build_success.png`
10. `10_restaurant_service_artifact.png`

Ảnh chụp thật từ Kitty và browser trên Hyprland workspace **13**, tách khỏi workspace 12 đang dùng cho SS08 Exercise 02. Screenshot 03 là Settings → Actions → Runners thật với Idle; 07 là run success thật. Không có token, private key, runner credential hoặc log nhạy cảm.

![Compose và biến cấu hình không nhạy cảm](homework/session_07/exercise_04/01_runner_docker_compose.png)
![Runner container đang hoạt động](homework/session_07/exercise_04/02_runner_container_running.png)
![GitHub Settings: runner Idle](homework/session_07/exercise_04/03_registered_runner_idle.png)
![Docker daemon access trong runner](homework/session_07/exercise_04/04_runner_docker_access.png)
![Persistent runner work volume](homework/session_07/exercise_04/05_runner_workspace_volume.png)
![Workflow labels, Java 17 và bootJar](homework/session_07/exercise_04/06_self_hosted_ci_workflow.png)
![Remote GitHub Actions success](homework/session_07/exercise_04/07_github_actions_success.png)
![API routing: đúng runner ID và label](homework/session_07/exercise_04/08_runner_label_routing_verified.png)
![Gradle bootJar thành công](homework/session_07/exercise_04/09_restaurant_service_build_success.png)
![Artifact đã download và kiểm tra](homework/session_07/exercise_04/10_restaurant_service_artifact.png)

Hash của 10 PNG: [SHA256SUMS](homework/session_07/exercise_04/SHA256SUMS). Kiểm tra từ thư mục evidence: `sha256sum -c SHA256SUMS`.

## 10. Reproduce / cleanup

Chi tiết nằm trong:

- [docs/research-notes.md](docs/research-notes.md)
- [docs/runner-architecture.md](docs/runner-architecture.md)
- [docs/ci-verification.md](docs/ci-verification.md)
- [docs/runner-lifecycle.md](docs/runner-lifecycle.md)
- [linux_commands.txt](homework/session_07/exercise_04/linux_commands.txt)

Tái tạo trên guest **sau khi bảo đảm VM không có assignment khác dùng Docker socket**:

```bash
# Workstation: chỉ bật VM hiện có nếu đang tắt và đã kiểm tra RAM
bash /home/white_ember/DevOps-Lab/md05_ss08_bai_01/scripts/start-vm.sh
ssh rikkei-ci-runner
# Guest: ~/ss07-bai-04 đã chứa runner/, scripts/, docker-compose.yml, .env.example
cp .env.example .env
chmod 600 .env
stat -c '%g' /var/run/docker.sock   # cập nhật DOCKER_SOCKET_GID nếu khác 988
sudo -n docker compose config -q
sudo -n docker compose build runner
```

Giữ repo PRIVATE rồi stream token từ workstation, không in token:

```bash
set -o pipefail
gh api --method POST repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners/registration-token --jq .token \
  | ssh rikkei-ci-runner 'cd ~/ss07-bai-04; bash scripts/register-runner.sh'
ssh rikkei-ci-runner 'cd ~/ss07-bai-04; bash scripts/verify-runner.sh'
```

Sau final HEAD workflow thành công và không còn job queued/running:

```bash
gh api --method POST \
  repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners/remove-token --jq .token \
  | ssh rikkei-ci-runner 'cd ~/ss07-bai-04; bash scripts/remove-runner.sh'
gh api repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners --jq .total_count
gh repo edit ng-trng-phcc/md05_ss07_bai_04 --visibility public --accept-visibility-change-consequences
```

Final submission dùng runner **deregister sau verification** để public an toàn; trạng thái cleanup thực tế được ghi trong Release notes sau final run. Authentication/work volumes phải được xóa **trước** khi PUBLIC. Khi runner không còn registered, các push sau này sẽ queue cho đến khi đăng ký runner compatible mới; khôi phục PRIVATE/access restrictions trước khi đăng ký lại. Không để socket-enabled runner chạy thường trực trên repository public.

**DooD không loại bỏ quyền root:** dù runner là non-root và container không privileged, quyền Docker socket rootful vẫn tương đương kiểm soát/root của Ubuntu host. `group_add: 988` chỉ giải quyết quyền Unix socket, không làm Docker API ít quyền hơn. Không đổi `chmod` socket, không chia sẻ filesystem/SSH agent workstation. Self-hosted persistent runner không có cùng mức clean isolation như fresh GitHub-hosted VM.

## 11. Báo cáo

[Release](https://github.com/ng-trng-phcc/md05_ss07_bai_04/releases/tag/ss07-bai-04) và final report ghi URL run cuối, commit SHA, JAR checksum, trạng thái cleanup và **19 assets**: 10 PNG + commands + Compose + CI YAML + 4 reports + final remote JAR + checksum. Artifact CI giữ 3 ngày, JAR final được giữ trong Release để chấm bài. Không sửa original SS05 repository hoặc hạ tầng monitoring; giữ VM và image để tái sử dụng.
