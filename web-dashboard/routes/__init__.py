"""Blueprints del dashboard ITAC."""
from .overview import bp as overview_bp
from .services import bp as services_bp
from .metrics import bp as metrics_bp
from .logs import bp as logs_bp
from .backups import bp as backups_bp
from .api import bp as api_bp
from .grafana import bp as grafana_bp

__all__ = [
    "overview_bp",
    "services_bp",
    "metrics_bp",
    "logs_bp",
    "backups_bp",
    "api_bp",
    "grafana_bp",
]
