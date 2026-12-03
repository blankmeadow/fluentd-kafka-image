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

## 发布到 Quay

在 Quay 创建目标仓库，给用于发布的 [Robot Account](https://docs.quay.io/glossary/robot-accounts.html) 分配目标仓库的 Write 权限。若希望用户匿名拉取，在 Quay 将仓库设置为公开。

在 GitHub 仓库的 **Settings → Secrets and variables → Actions** 配置：

- 变量 `QUAY_IMAGE`，如 `quay.io/<你的命名空间>/fluentd-kafka`，不带标签。
- Secret `QUAY_USERNAME`，填写完整的 Robot Account 用户名。
- Secret `QUAY_TOKEN`，填写该账号的 token。

推送 Git 标签后，[Quay image release](.github/workflows/quay-release.yml) 会先在 amd64 和 arm64 上验证 `kafka2`，再把两种架构发布到同一个 Quay 镜像标签。普通提交不会发布镜像。也可以在 Actions 页面手动运行这个工作流，只构建和验证。

```bash
git tag -a v4.2.4-kafka2-upstream -m 'Fluentd 4.2.4 with Kafka output'
git push origin v4.2.4-kafka2-upstream
```

如果手里已经有离线包，可以直接推送。先执行 `skopeo login quay.io`，再执行：

```bash
./scripts/import-oci.sh fluentd-kafka-v4.2.4-kafka2-upstream-multiarch-oci.tar \
  quay.io/your-namespace/fluentd-kafka:v4.2.4-kafka2-upstream
```

升级前保留正在使用的镜像标签或摘要。需要回退时，将 DaemonSet 的镜像改回该版本。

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
