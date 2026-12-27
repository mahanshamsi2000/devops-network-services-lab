FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends openssh-server openssh-client python3 curl iproute2 \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /run/sshd /srv/server_site /srv/client_site \
 && echo "SERVER-SIDE internal page" > /srv/server_site/index.html \
 && echo "CLIENT-SIDE dev app" > /srv/client_site/index.html \
 && useradd -m -s /bin/bash lab && usermod -p '*' lab \
 && mkdir -p /home/lab/.ssh && chmod 700 /home/lab/.ssh && chown lab:lab /home/lab/.ssh \
 && printf 'PasswordAuthentication no\nPermitRootLogin no\n' >> /etc/ssh/sshd_config
