# fluentd-kafka-image

为 `quay.io/mike_van2021/fluentd-kafka:v4.2.4` 补装 Kafka 输出插件，保留 Linux amd64 / arm64 架构，并记录原始镜像构建方式的调查结果。

## 已确认与推测

- 原始 `v4.2.4` 的多架构索引摘要是 `sha256:1cf5b15f90b3c5bcaea61d32d9f7a730e5049a25f362409766e73dd7e7aebec4`，包含 Linux amd64 和 arm64。
- 实测原始两个架构均为 Fluentd 1.15.3，且未安装 `fluent-plugin-kafka`。
- 逐层比对确认，两个架构均继承自 `quay.io/fluentd_elasticsearch/fluentd:v4.2.4`，并在最上层调整了 Elasticsearch 相关 gem。另已找到 `v3.0.1` 的上游构建源码。详见 [历史调查](docs/history.md)。
- 本仓库 `Dockerfile` 是基于原始镜像的新派生构建，不是声称找回了原始 Dockerfile。它在锁定的 Quay 原镜像上安装 `fluent-plugin-kafka` 0.19.2，提供 `@type kafka2`。部署时在 Fluentd 的 `<match>` 中选择该输出。插件依赖未全部锁定，因此未来重新构建的内容未必与已有离线包逐字节一致。

## 构建与验证

联网并准备好支持对应架构的 Docker Buildx：

```bash
# 一次构建并推送多架构镜像；替换为自己的仓库。
docker buildx build --platform linux/amd64,linux/arm64 \
  -t registry.example.com/project/fluentd-kafka:v4.2.4-kafka2 --push .
```

先登录目标仓库，并确保具有推送权限。若只需在本机验证单个架构，可使用 `docker build -t fluentd-kafka:test .`，再执行：

```bash
docker run --rm --entrypoint fluentd \
  -v "$(pwd)/tests/kafka2.conf:/tmp/kafka2.conf:ro" \
  fluentd-kafka:test --dry-run -c /tmp/kafka2.conf
```

`--dry-run` 验证配置能加载插件，不验证 Kafka 网络、认证或消息投递。请使用真实配置另行测试连接。

## 已生成的离线包

在调查环境中，已从两个架构的原始镜像构建修复版并通过配置试运行，然后打包为 OCI archive。该归档属于构建产物，不包含在 Git 仓库中。传到内网后，可在安装 Skopeo 并登录仓库后推送：

```bash
sha256sum -c fluentd-kafka-v4.2.4-kafka2-multiarch-oci.tar.sha256
skopeo copy --all --format v2s2 \
  oci-archive:fluentd-kafka-v4.2.4-kafka2-multiarch-oci.tar:v4.2.4-kafka2 \
  docker://registry.example.com/project/fluentd-kafka:v4.2.4-kafka2
```

对于 HTTP 或非受信任证书的仓库，按实际网络环境设置 `--dest-tls-verify=false`。
