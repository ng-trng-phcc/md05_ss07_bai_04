# Rikkei DevOps — Module 05 / Session 07 / Exercise 04

## Self-hosted GitHub Actions Runner và Restaurant Service CI

> Bản này sử dụng **QuickBite restaurant-service thật** từ SS05 và chạy `bootJar` trên runner repository-scoped trong VM Ubuntu tách biệt. Các kết quả có dấu `PENDING` chỉ được thay bằng bằng chứng thật sau khi GitHub Actions hoàn thành; không dùng ảnh hoặc log giả.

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

Trong lúc runner có quyền Docker, repository phải PRIVATE. Workflow chỉ nghe `push` vào `main`, `permissions: contents: read`, không có `pull_request_target` hoặc execution từ fork/untrusted PR.

## 6. Compose đầy đủ

Xem file [docker-compose.yml](docker-compose.yml). Các identifiers bắt buộc:

```text
project:       rikkei-ss07-bai04
container:     rikkei-ss07-bai04-runner
image:         rikkei-ss07-bai04-runner:1.0
runner:        quickbite-restaurant-ss07-bai04
custom label:  quickbite-restaurant-ci
work volume:   rikkei-ss07-bai04_runner-work
```

## 7. Workflow đầy đủ

Xem [`.github/workflows/ci.yml`](.github/workflows/ci.yml). Các điểm chính:

- `runs-on`: `self-hosted`, `linux`, `x64`, `quickbite-restaurant-ci` — tất cả labels phải match cùng một runner.
- `actions/checkout`, `actions/setup-java`, `actions/upload-artifact` pin theo commit SHA đã kiểm tra; runner `2.339.1` đáp ứng Node 24 yêu cầu của các action versions đã chọn.
- `persist-credentials: false`.
- `docker info` thực thi trong job, sau đó setup Temurin Java 17.
- `chmod +x ./gradlew`, kiểm tra Java/Gradle, rồi `./gradlew --no-daemon --max-workers=2 -I ci/java17.init.gradle clean bootJar` để phù hợp guest 2 vCPU/2 GiB.
- Kiểm tra `BOOT-INF/classes/.../RestaurantServiceApplication.class`, SHA-256, upload `restaurant-service-artifact` retention 3 ngày.

## 8. Kết quả CI và artifact

| Hạng mục | Giá trị thực tế |
|---|---|
| Final HEAD | `PENDING` |
| Workflow run URL | `PENDING` |
| Runner ID/name từ job metadata | `PENDING` |
| Requested labels / job conclusion | `PENDING` |
| Java 17 / Gradle | `PENDING` |
| Docker daemon result | `PENDING` |
| Artifact ID/name | `PENDING` / `restaurant-service-artifact` |
| JAR / size | `restaurant-service.jar` / `PENDING` |
| Remote SHA-256 = downloaded SHA-256 | `PENDING` |

Không coi `runs-on` là proof. Proof bắt buộc lấy từ `gh api .../actions/runs/RUN_ID/jobs`, so sánh runner ID/name thật với repository Settings → Actions → Runners và download artifact từ **chính run đó**.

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

Ảnh phải là screenshot thật từ terminal/browser/VS Code trên Hyprland; không chụp token, private key, runner credential hoặc log nhạy cảm.

## 10. Reproduce / cleanup

Chi tiết nằm trong:

- [docs/research-notes.md](docs/research-notes.md)
- [docs/runner-architecture.md](docs/runner-architecture.md)
- [docs/ci-verification.md](docs/ci-verification.md)
- [docs/runner-lifecycle.md](docs/runner-lifecycle.md)
- [linux_commands.txt](homework/session_07/exercise_04/linux_commands.txt)

Sau final HEAD workflow thành công và không còn job queued/running:

```bash
gh api --method POST \
  repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners/remove-token --jq .token \
  | ssh rikkei-ci-runner 'cd ~/ss07-bai-04; bash scripts/remove-runner.sh'
gh api repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners --jq .total_count
gh repo edit ng-trng-phcc/md05_ss07_bai_04 --visibility public --accept-visibility-change-consequences
```

Final runner phải deregistered và authentication/work volumes phải được xóa **trước** khi PUBLIC. Khi runner không còn registered, các push sau này sẽ queue cho đến khi đăng ký runner compatible mới; không để socket-enabled runner chạy thường trực trên repository public.

## 11. Báo cáo

Release và final report sẽ bổ sung URL run cuối, commit SHA, JAR checksum, trạng thái cleanup và 19 Release assets sau khi các bước thật hoàn tất. Không sửa original SS05 repository hoặc hạ tầng monitoring.
