# --- Etapa 1: builder ---
FROM python:3.12-slim AS builder

ENV PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /build
COPY requirements.txt .
RUN pip install --prefix=/install --no-deps -r requirements.txt && \
    pip install --prefix=/install -r requirements.txt

# --- Etapa 2: runtime ---
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH=/install/bin:$PATH \
    PYTHONPATH=/install/lib/python3.12/site-packages

# Dependencias del SO: curl para healthcheck
RUN apt-get update && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

# Usuario no-root
RUN groupadd -r itac && useradd -r -g itac -u 1000 itac

WORKDIR /app
COPY --from=builder /install /install
COPY . .

# Descargar Chart.js y su adaptador de fechas al directorio static/js
# (servidos localmente para no depender de CDN externo)
RUN curl -fsSL -o static/js/chart.umd.min.js \
    https://cdn.jsdelivr.net/npm/chart.js@4.4.4/dist/chart.umd.min.js \
 && curl -fsSL -o static/js/chartjs-adapter-date-fns.bundle.min.js \
    https://cdn.jsdelivr.net/npm/chartjs-adapter-date-fns@3.0.0/dist/chartjs-adapter-date-fns.bundle.min.js

RUN chown -R itac:itac /app
USER itac

EXPOSE 5000

HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD curl -fsS http://localhost:5000/api/health || exit 1

CMD ["gunicorn", "-w", "2", "-b", "0.0.0.0:5000", "--access-logfile", "-", "app:app"]
