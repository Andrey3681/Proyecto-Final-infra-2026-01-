"""Embeber Grafana en un iframe (sub-path /grafana servido por nginx)."""
from flask import Blueprint, render_template

bp = Blueprint("grafana", __name__, url_prefix="/grafana-embed")


@bp.route("/")
def index():
    return render_template("grafana.html")
