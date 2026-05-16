"""Vista de resumen general."""
from flask import Blueprint, current_app, render_template

from services.docker_client import DockerService
from services.prometheus_client import PrometheusClient

bp = Blueprint("overview", __name__)


@bp.route("/")
def index():
    cfg = current_app.config
    prom = PrometheusClient(cfg["PROMETHEUS_URL"])
    docker_svc = DockerService()

    # Estado de contenedores (vía Docker SDK)
    running = {c["name"]: c for c in docker_svc.list_containers()}
    cards = []
    for svc in cfg["EXPECTED_SERVICES"]:
        c = running.get(svc["container"])
        if c:
            healthy = c["health"] in ("healthy", "n/a") and c["status"] == "running"
            estado = "healthy" if healthy else "warning" if c["status"] == "running" else "error"
            detalle = f"{c['status']} · {c['health']}"
        else:
            estado = "error"
            detalle = "no encontrado"
        cards.append({
            "name": svc["name"],
            "ip": svc["ip"],
            "estado": estado,
            "detalle": detalle,
        })

    # Conteos rápidos
    total = len(cards)
    healthy = sum(1 for c in cards if c["estado"] == "healthy")
    warning = sum(1 for c in cards if c["estado"] == "warning")
    error = sum(1 for c in cards if c["estado"] == "error")

    # KPIs adicionales (consultas a Prometheus)
    kpis = _query_kpis(prom)

    return render_template(
        "overview.html",
        cards=cards,
        kpi_total=total,
        kpi_healthy=healthy,
        kpi_warning=warning,
        kpi_error=error,
        kpis=kpis,
    )


def _query_kpis(prom: PrometheusClient) -> dict:
    """Captura métricas clave del host para mostrar arriba del overview."""
    def first_value(resp, default="—"):
        try:
            return resp["data"]["result"][0]["value"][1]
        except (KeyError, IndexError, TypeError):
            return default

    cpu_q = '100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)'
    ram_q = '(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100'
    disk_q = ('100 - (node_filesystem_avail_bytes{mountpoint="/srv/itac/data"} / '
              'node_filesystem_size_bytes{mountpoint="/srv/itac/data"} * 100)')
    uptime_q = 'node_time_seconds - node_boot_time_seconds'

    cpu = first_value(prom.query(cpu_q))
    ram = first_value(prom.query(ram_q))
    disk = first_value(prom.query(disk_q))
    uptime = first_value(prom.query(uptime_q))

    def fmt_pct(v):
        try:
            return f"{float(v):.1f}%"
        except (TypeError, ValueError):
            return "—"

    def fmt_uptime(v):
        try:
            secs = int(float(v))
            d, secs = divmod(secs, 86400)
            h, secs = divmod(secs, 3600)
            m, _ = divmod(secs, 60)
            return f"{d}d {h}h {m}m"
        except (TypeError, ValueError):
            return "—"

    return {
        "cpu": fmt_pct(cpu),
        "ram": fmt_pct(ram),
        "disk": fmt_pct(disk),
        "uptime": fmt_uptime(uptime),
    }
