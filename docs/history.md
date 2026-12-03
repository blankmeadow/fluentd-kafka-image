# 原始镜像调查记录

调查对象：`quay.io/mike_van2021/fluentd-kafka:v4.2.4`，2026-12-03 检查。

实际检查了 amd64 镜像历史，最上层记录为：

```dockerfile
RUN gem install elasticsearch -v 7.6.0 \
 && gem install fluent-plugin-elasticsearch -v 4.0.7 \
 && gem uninstall fluent-plugin-elasticsearch -v 5.2.4 \
 && gem uninstall elasticsearch -v 8.5.2 \
 && gem uninstall elasticsearch-api -v 8.5.2 \
 && gem uninstall elastic-transport -v 8.1.0
```

最可能的构建结构是选用一个已有的 Fluentd 1.15.3 Kubernetes 日志采集镜像，再执行上述 `RUN`。从镜像历史可以还原这一层，基础镜像的 `FROM` 仍待确认。镜像中的 `/entrypoint.sh` 会加载 Elasticsearch 和 OpenSearch 客户端的辅助代码，再启动 Fluentd。

Fluent Operator 使用的 `kubesphere/fluentd:v1.15.3` 曾是一个候选，因为公开记录中出现了同一 Fluentd 路径和相近的插件版本。经比对未压缩层摘要（`rootfs.diff_ids`），检查时 Docker Hub 标签的两个架构以及公开问题中提到的旧 amd64 摘要，都没有与 Quay 对应架构共享首层。这几份镜像无法解释 Quay 镜像是如何直接添加上面这一层得到的。

参考：[Fluent Operator 的 Fluentd 说明](https://github.com/fluent/fluent-operator#fluentd)、[镜像执行路径与旧摘要](https://github.com/fluent/fluent-operator/issues/1187)、[插件版本的启动日志](https://github.com/fluent/fluent-operator/issues/995)。

这条 `RUN` 的实际效果是将 Elasticsearch 客户端从 8.x 切换到 7.6.0，并将 Fluentd 输出插件从 5.2.4 切换到 4.0.7。它可能是为了兼容旧版 Elasticsearch。历史记录无法判断这条命令为何进入名为 `fluentd-kafka` 的镜像。

amd64 历史中还出现 Debian apt、复制 `/usr/local/bundle/`、`entrypoint.sh` 和 Fluentd 配置等记录。这些属于继承或构建历史的线索，不足以证明其准确来源。

另有一个独立发现的旧 Dockerfile，以 `fluentd:v3.0.1` 为基础，尝试通过 yum 和 `/opt/td-agent/embedded/bin/fluent-gem` 安装 `fluentd-plugin-kafka`。它与本镜像实测到的 Debian、`/usr/local/bundle` 环境不同，不能证明两者存在构建关系。本仓库使用能提供 `kafka2` 的 `fluent-plugin-kafka`。

在同一 Quay 仓库中，`v3.0.1` 经检查仅包含 Linux amd64；仅凭重新打包无法产生 arm64 镜像。
