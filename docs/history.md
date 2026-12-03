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

最可能的构建结构是在已有的 Fluentd 镜像上执行上述 `RUN`。一个具体候选是 Fluent Operator 使用的 `kubesphere/fluentd:v1.15.3`。Fluent Operator 的公开记录展示了该镜像使用 `/usr/local/bundle/bin/fluentd`，相关部署也记录了 Fluentd 1.15.3 和 Elasticsearch 插件 5.2.4。Quay 镜像中的 `/entrypoint.sh` 使用同一 Fluentd 路径，并包含 Elasticsearch 和 OpenSearch 的加载逻辑。镜像层摘要仍需比对才能确认候选基础镜像和具体构建。

参考：[Fluent Operator 的 Fluentd 说明](https://github.com/fluent/fluent-operator#fluentd)、[镜像与执行路径](https://github.com/fluent/fluent-operator/issues/1187)、[相关插件版本的启动日志](https://github.com/fluent/fluent-operator/issues/995)。

这条 `RUN` 的实际效果是将 Elasticsearch 客户端从 8.x 切换到 7.6.0，并将 Fluentd 输出插件从 5.2.4 切换到 4.0.7。它可能是为了兼容旧版 Elasticsearch。历史记录无法判断这条命令为何进入名为 `fluentd-kafka` 的镜像。

amd64 历史中还出现 Debian apt、复制 `/usr/local/bundle/`、`entrypoint.sh` 和 Fluentd 配置等记录。这些属于继承或构建历史的线索，不足以证明其准确来源。

另有一个独立发现的旧 Dockerfile，以 `fluentd:v3.0.1` 为基础，尝试通过 yum 和 `/opt/td-agent/embedded/bin/fluent-gem` 安装 `fluentd-plugin-kafka`。它与本镜像实测到的 Debian、`/usr/local/bundle` 环境不同，不能证明两者存在构建关系。本仓库使用能提供 `kafka2` 的 `fluent-plugin-kafka`。

在同一 Quay 仓库中，`v3.0.1` 经检查仅包含 Linux amd64；仅凭重新打包无法产生 arm64 镜像。
