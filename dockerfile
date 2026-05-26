# 1. Imagen base con Python (necesario para setup.py y orquestador)
# agentic_devdocs exige Python >=3.12 para instalarse en editable.
FROM python:3.12-slim-bookworm

# 2. Instalación de dependencias del sistema y PHP
# Si Sury no responde, se usa fallback a paquetes PHP de Debian para no romper el build.
RUN set -eux; \
        apt-get update; \
        apt-get install -y \
            bash \
            bash-completion \
            git \
            curl \
            less \
            nano \
            vim-tiny \
            procps \
            iproute2 \
            iputils-ping \
            jq \
            unzip \
            docker.io \
            docker-compose \
            sqlite3 \
            libsqlite3-dev \
            ca-certificates \
            lsb-release \
            gnupg; \
        if curl -fsSL https://packages.sury.org/php/README.txt -o /tmp/sury-setup.sh; then \
            bash /tmp/sury-setup.sh; \
            apt-get update; \
            apt-get install -y php8.4-cli php8.4-xml php8.4-zip php8.4-curl php8.4-sqlite3 php8.4-xdebug php8.4-mbstring; \
        else \
            echo "WARN: packages.sury.org no disponible, usando PHP de Debian"; \
            apt-get install -y php-cli php-xml php-zip php-curl php-sqlite3 php-xdebug php-mbstring; \
        fi; \
        rm -f /tmp/sury-setup.sh; \
        apt-get clean; \
        rm -rf /var/lib/apt/lists/*

# 3. Instalación de Composer (para agentic_debug) [4]
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# 4. Instalación de Node.js y Playwright (para agentic_sitemap) [4]
# El sitemap crawler necesita Chromium para navegar por Moodle [4]
# Se coloca aquí ANTES del git clone para reutilizar caché en futuras builds
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - \
    && apt-get install -y nodejs \
    && npx playwright install --with-deps chromium

# 5. GitHub CLI
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
    && apt-get update \
    && apt-get install -y gh

# 6. Instalación de Claude Code (CLI Agéntica)
RUN npm install -g @anthropic-ai/claude-code

# 7. Configuración del entorno de trabajo
WORKDIR /app

# 8. Clonar repositorio completo de agentic_ai_central
# Se coloca al final porque cambia frecuentemente
RUN git clone https://github.com/durenadev/agentic_ai_central.git /tmp/agentic_ai_central \
    && cp -a /tmp/agentic_ai_central/. /app/ \
    && rm -rf /tmp/agentic_ai_central

# 9. Variables de entorno críticas
# MOODLE_DOCKER_WWWROOT es esencial para vincular el orquestador con el código
ENV MOODLE_DOCKER_WWWROOT=/app/moodle
ENV PYTHONUNBUFFERED=1
ENV TERM=xterm-256color
ENV LANG=C.UTF-8

# 10. Shell de trabajo más cómoda para sesiones interactivas
RUN printf '\n# Agentic shell defaults\nif [ -f /etc/bash_completion ]; then\n  . /etc/bash_completion\nfi\n' >> /root/.bashrc \
    && printf 'export EDITOR=nano\n' >> /root/.bashrc \
    && printf 'export HISTSIZE=5000\n' >> /root/.bashrc \
    && printf 'alias ll="ls -alF --color=auto"\n' >> /root/.bashrc \
    && printf 'alias la="ls -A --color=auto"\n' >> /root/.bashrc \
    && printf 'alias l="ls -CF --color=auto"\n' >> /root/.bashrc \
    && printf 'alias gs="git status -sb"\n' >> /root/.bashrc \
    && printf 'PS1="\\[\\e[1;36m\\]agentic\\[\\e[0m\\]:\\[\\e[1;33m\\]\\w\\[\\e[0m\\]# "\n' >> /root/.bashrc

# 11. Comando por defecto
CMD ["python3", "setup.py"]