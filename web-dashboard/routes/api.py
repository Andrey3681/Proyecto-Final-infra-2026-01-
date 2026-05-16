"""API JSON consumida por Chart.js en el frontend."""
import time

from flask import Blueprint, current_app, jsonify, request

from services.prometheus_client import PrometheusClient

bp = Blueprint("api", __name__, url_prefix="/api")


@bp.route("/health")
def health():
    return jsonify({"status": "ok", "service": "itac-dashboard"})


@bp.route("/metrics/query_range")
def query_range():
    """
    /api/metrics/query_range?expr=<PromQL>&minutes=15&step=15
    Devuelve series listas para Chart.js.
    """
    expr = request.args.get("expr", "").strip()
    if not expr:
        return jsonify({"error": "missing expr"}), 400
    try:
        minutes = max(1, int(request.args.get("minutes", 15)))
        step = max(5, int(request.args.get("step", 15)))
    except ValueError:
        return jsonify({"error": "bad numeric param"}), 400

    end = time.time()
    start = end - minutes * 60

    prom = PrometheusClient(current_app.config["PROMETHEUS_URL"])
    raw = prom.query_range(expr, start, end, step)
    return jsonify({
        "expr": expr,
        "minutes": minutes,
        "step": step,
        "datasets": _to_chartjs(raw),
    })


def _to_chartjs(raw: dict) -> list[dict]:
    """Convierte una respuesta de query_range a formato Chart.js."""
    datasets = []
    try:
        for serie in raw["data"]["result"]:
            label = _label_from_metric(serie.get("metric", {}))
            points = [
                {"x": int(ts * 1000), "y": _safe_float(value)}
                for ts, value in serie.get("values", [])
            ]
            datasets.append({"label": label, "data": points})
    except (KeyError, TypeError):
        pass
    return datasets


def _label_from_metric(metric: dict) -> str:
    if not metric:
        return "serie"
    # Preferir name si existe, después instance/job
    for key in ("name", "container", "instance", "device", "mountpoint", "job"):
        if key in metric:
            return metric[key]
    return ",".join(f"{k}={v}" for k, v in list(metric.items())[:2])


def _safe_float(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None
