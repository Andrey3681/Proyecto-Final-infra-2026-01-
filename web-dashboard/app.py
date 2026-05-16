"""Entrypoint del dashboard ITAC."""
from flask import Flask

from config import Config
from routes import (
    api_bp,
    backups_bp,
    grafana_bp,
    logs_bp,
    metrics_bp,
    overview_bp,
    services_bp,
)


def create_app() -> Flask:
    flask_app = Flask(__name__)
    flask_app.config.from_object(Config)

    flask_app.register_blueprint(overview_bp)
    flask_app.register_blueprint(services_bp)
    flask_app.register_blueprint(metrics_bp)
    flask_app.register_blueprint(logs_bp)
    flask_app.register_blueprint(backups_bp)
    flask_app.register_blueprint(grafana_bp)
    flask_app.register_blueprint(api_bp)

    # Variables globales para los templates
    @flask_app.context_processor
    def inject_globals():
        return {
            "company_name": Config.COMPANY_NAME,
            "dashboard_title": Config.DASHBOARD_TITLE,
        }

    return flask_app


app = create_app()


if __name__ == "__main__":
    # Solo para desarrollo local (en producción se usa gunicorn).
    app.run(host="0.0.0.0", port=5000, debug=True)
