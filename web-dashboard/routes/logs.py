"""Vista de logs del sistema (monitor.sh + journal proxy via archivo)."""
import os
from collections import deque

from flask import Blueprint, current_app, render_template

bp = Blueprint("logs", __name__, url_prefix="/logs")


@bp.route("/")
def index():
    log_path = current_app.config["LOG_FILE"]
    content = _tail_file(log_path, n=300)
    return render_template("logs.html",
                           log_path=log_path,
                           lines=content,
                           exists=os.path.exists(log_path))


def _tail_file(path: str, n: int = 200) -> list[str]:
    if not os.path.exists(path):
        return []
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return list(deque(f, maxlen=n))
    except OSError:
        return ["(no se pudo abrir el archivo de log)"]
