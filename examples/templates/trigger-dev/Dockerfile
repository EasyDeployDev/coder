FROM codercom/enterprise-node:ubuntu

USER root

RUN apt-get update \
  && apt-get install -y --no-install-recommends protobuf-compiler \
  && rm -rf /var/lib/apt/lists/*

USER coder
