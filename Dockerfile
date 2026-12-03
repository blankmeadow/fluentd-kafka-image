# Derived image: the original v4.2.4 Dockerfile is not available.
# The digest pins the multi-platform index, not just one architecture.
ARG BASE_IMAGE=quay.io/mike_van2021/fluentd-kafka@sha256:1cf5b15f90b3c5bcaea61d32d9f7a730e5049a25f362409766e73dd7e7aebec4
FROM ${BASE_IMAGE}
USER root
RUN fluent-gem install fluent-plugin-kafka --version 0.19.2 --no-document \
    && fluent-gem list --local fluent-plugin-kafka
