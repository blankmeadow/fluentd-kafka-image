# fluentd-kafka-image

基于 `quay.io/fluentd_elasticsearch/fluentd:v4.2.4` 构建 Kafka 输出镜像，支持 Linux amd64 和 arm64。

镜像内含 Fluentd 1.15.3 和 `fluent-plugin-kafka` 0.19.2。使用 `@type kafka2` 将日志写入 Kafka。

## 构建与验证

联网并准备好支持对应架构的 Docker Buildx：

```bash
# 一次构建并推送多架构镜像；替换为自己的仓库。
docker buildx build --platform linux/amd64,linux/arm64 \
  -t registry.example.com/project/fluentd-kafka:v4.2.4-kafka2-upstream --push .
```

先登录目标仓库，并确保具有推送权限。若只需在本机验证单个架构，可使用 `docker build -t fluentd-kafka:test .`，再执行：

```bash
docker run --rm --entrypoint fluentd \
  -v "$(pwd)/tests/kafka2.conf:/tmp/kafka2.conf:ro" \
  fluentd-kafka:test --dry-run -c /tmp/kafka2.conf
```

`--dry-run` 验证配置能加载插件，不验证 Kafka 网络、认证或消息投递。请使用真实配置另行测试连接。

## Kubernetes 部署

更新 Fluentd DaemonSet 的容器镜像后，在容器的 `env` 中加入以下配置。Kubernetes 会把当前 Pod 所在的节点名注入 `K8S_NODE_NAME`，让 `kubernetes_metadata` 插件只监听本节点的 Pod。

```yaml
env:
  - name: K8S_NODE_NAME
    valueFrom:
      fieldRef:
        fieldPath: spec.nodeName
```

在 Fluentd 配置的 `<match>` 中使用 `@type kafka2`，并填入实际的 Kafka broker 和 topic。可以参考 [最小配置](tests/kafka2.conf)。DaemonSet 滚动更新完成后，检查新 Pod 的节点名和启动日志：

```bash
kubectl -n <命名空间> exec <Fluentd-Pod> -- printenv K8S_NODE_NAME
kubectl -n <命名空间> logs <Fluentd-Pod>
```

## 离线转运

在外网机器用 Podman 构建并导出 amd64 和 arm64 OCI 归档。macOS 上先运行 `podman machine start`，确保 Podman 虚拟机可以读取仓库目录。如果虚拟机需要代理，可设置 `PODMAN_VM_PROXY` 为虚拟机能访问的代理地址。

```bash
./scripts/export-oci.sh
```

将生成的 `.tar`、`.sha256` 和 `scripts/import-oci.sh` 复制到内网机器的同一个目录。在安装 Skopeo 并登录目标仓库后执行：

```bash
./import-oci.sh fluentd-kafka-v4.2.4-kafka2-upstream-multiarch-oci.tar \
  registry.example.com/project/fluentd-kafka:v4.2.4-kafka2-upstream
```

导入脚本会推送两个架构。如果同目录中有 `.sha256`，脚本会先校验归档。目标仓库默认为 HTTPS。对于 HTTP 仓库，可在命令前加 `TLS_VERIFY=false`。
