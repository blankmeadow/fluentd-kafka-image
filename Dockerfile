# Pin the upstream multi-platform image index.
ARG BASE_IMAGE=quay.io/fluentd_elasticsearch/fluentd@sha256:4a8e740f9a22ce9773b03ee6bcf5d727988c6e231bcc97e1520858f4310224e0
FROM ${BASE_IMAGE}
USER root
RUN fluent-gem install fluent-plugin-kafka --version 0.19.2 --no-document \
    && fluent-gem list --local fluent-plugin-kafka
