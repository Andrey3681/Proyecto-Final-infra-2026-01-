"""Configuración central del dashboard ITAC."""
import os


class Config:
    SECRET_KEY = os.environ.get("DASHBOARD_SECRET_KEY", "itac-dev-secret")

    # URLs de los servicios internos
    PROMETHEUS_URL = os.environ.get("PROMETHEUS_URL", "http://prometheus:9090")
    GRAFANA_URL = os.environ.get("GRAFANA_URL", "http://grafana:3000")

    # Ruta de logs (montada desde el host)
    LOG_FILE = os.environ.get("ITAC_LOG_FILE", "/var/log/itac/monitor.log")
    BACKUP_DIR = os.environ.get("ITAC_BACKUP_DIR", "/var/backups/itac")

    # Servicios que esperamos ver en ITACNET (para tarjetas de salud)
    EXPECTED_SERVICES = [
        {"name": "nginx",             "container": "itac-nginx",            "ip": "172.20.0.10"},
        {"name": "web-dashboard",     "container": "itac-dashboard",        "ip": "172.20.0.11"},
        {"name": "postgres",          "container": "itac-postgres",         "ip": "172.20.0.20"},
        {"name": "ssh-server",        "container": "itac-ssh",              "ip": "172.20.0.30"},
        {"name": "ntp",               "container": "itac-ntp",              "ip": "172.20.0.40"},
        {"name": "samba",             "container": "itac-samba",            "ip": "172.20.0.50"},
        {"name": "prometheus",        "container": "itac-prometheus",       "ip": "172.20.0.60"},
        {"name": "grafana",           "container": "itac-grafana",          "ip": "172.20.0.61"},
        {"name": "node-exporter",     "container": "itac-node-exporter",    "ip": "172.20.0.62"},
        {"name": "cadvisor",          "container": "itac-cadvisor",         "ip": "172.20.0.63"},
        {"name": "postgres-exporter", "container": "itac-postgres-exporter", "ip": "172.20.0.64"},
    ]

    # Branding
    COMPANY_NAME = "ITAC"
    DASHBOARD_TITLE = "Panel de Infraestructura ITAC"
