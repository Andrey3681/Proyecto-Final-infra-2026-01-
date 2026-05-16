"""Gráficas de métricas que consumen Prometheus."""
from flask import Blueprint, render_template

bp = Blueprint("metrics", __name__, url_prefix="/metrics")


# Mapeo de gráficas → consulta PromQL (servidas por la API JS al cargar la página).
CHART_DEFINITIONS = [
    {
        "id": "cpu",
        "title": "Uso de CPU del host (%)",
        "unit": "%",
        "query": (
            "100 - (avg by(instance) "
            "(rate(node_cpu_seconds_total{mode=\"idle\"}[2m])) * 100)"
        ),
    },
    {
        "id": "ram",
        "title": "Uso de RAM del host (%)",
        "unit": "%",
        "query": (
            "(1 - (node_memory_MemAvailable_bytes / "
            "node_memory_MemTotal_bytes)) * 100"
        ),
    },
    {
        "id": "disk",
        "title": "Uso disco /srv/itac/data (%)",
        "unit": "%",
        "query": (
            "100 - (node_filesystem_avail_bytes{mountpoint=\"/srv/itac/data\"} / "
            "node_filesystem_size_bytes{mountpoint=\"/srv/itac/data\"} * 100)"
        ),
    },
    {
        "id": "net",
        "title": "Red — bytes recibidos por segundo (host)",
        "unit": "B/s",
        "query": 'sum(rate(node_network_receive_bytes_total{device!~"lo|docker.*"}[2m]))',
    },
    {
        "id": "containers_cpu",
        "title": "CPU por contenedor (%)",
        "unit": "%",
        "query": (
            'sum(rate(container_cpu_usage_seconds_total{name=~"itac-.+"}[2m])) '
            'by (name) * 100'
        ),
    },
    {
        "id": "containers_mem",
        "title": "Memoria por contenedor (MiB)",
        "unit": "MiB",
        "query": (
            'container_memory_usage_bytes{name=~"itac-.+"} / 1024 / 1024'
        ),
    },
]


@bp.route("/")
def index():
    return render_template("metrics.html", charts=CHART_DEFINITIONS)
