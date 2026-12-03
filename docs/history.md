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

将两个架构的未压缩镜像层摘要（`rootfs.diff_ids`）与 [上游 v4.2.4](https://quay.io/repository/fluentd_elasticsearch/fluentd?tab=tags) 比对后，确认 `mike_van2021/fluentd-kafka:v4.2.4` 的 amd64 和 arm64 镜像均完整继承了 `quay.io/fluentd_elasticsearch/fluentd:v4.2.4` 的 9 层，再增加上面这一层。原来的构建相当于以该上游镜像为基础，调整 Elasticsearch 依赖。此前比对的 `kubesphere/fluentd:v1.15.3` 镜像层与 Quay 镜像不匹配。

这条 `RUN` 的实际效果是将 Elasticsearch 客户端从 8.x 切换到 7.6.0，并将 Fluentd 输出插件从 5.2.4 切换到 4.0.7。它可能是为了兼容旧版 Elasticsearch。历史记录无法判断这条命令为何进入名为 `fluentd-kafka` 的镜像。

amd64 历史中还出现 Debian apt、复制 `/usr/local/bundle/`、`entrypoint.sh` 和 Fluentd 配置等记录。这些属于继承或构建历史的线索，不足以证明其准确来源。

另有一个独立发现的旧 Dockerfile，以 `fluentd:v3.0.1` 为基础，尝试通过 yum 和 `/opt/td-agent/embedded/bin/fluent-gem` 安装 `fluentd-plugin-kafka`。它与本镜像实测到的 Debian、`/usr/local/bundle` 环境不同，不能证明两者存在构建关系。本仓库使用能提供 `kafka2` 的 `fluent-plugin-kafka`。

## v3.0.1 与 arm64

`quay.io/mike_van2021/fluentd-kafka:v3.0.1` 和上游 `quay.io/fluentd_elasticsearch/fluentd:v3.0.1` 在 Quay 均为 Linux amd64 单架构。定制镜像完整继承了上游的 9 个镜像层，另有卸载及安装 Kafka 插件的两层。最后一层中的 gem 规格显示安装的是 `fluent-plugin-kafka 0.19.0`，依赖为 `ruby-kafka 1.5.0`、`digest-crc 0.6.4` 和 `ltsv 0.1.2`。

已找到 [Kubernetes 上游构建源码](https://github.com/kubernetes/kubernetes/tree/335bfe091131ea1024351095d8437772d02ff2d6/cluster/addons/fluentd-elasticsearch/fluentd-es-image)。其 Makefile 标记 `v3.0.1`，Gemfile 锁定 Fluentd 1.9.3。原镜像配置记录了 Ruby 2.7.1。Docker Hub 的 `ruby:2.7.1-slim-buster` 有 Linux arm64 版本，可以用来重建。上游 Dockerfile 把 jemalloc 的路径写成了 x86_64，构建 arm64 时需改为正确的架构路径，并重新编译带原生扩展的 gem。

重建路线是使用同一份上游源码和依赖约束，构建并验证 arm64 原生镜像，再与 amd64 组合成新标签。建议在两个架构分别检查启动、`kafka2` 配置以及 Kafka 消息投递。本次只验证了镜像来源、插件版本和基础镜像架构，尚未构建或验证 arm64 的 `v3.0.1`。
