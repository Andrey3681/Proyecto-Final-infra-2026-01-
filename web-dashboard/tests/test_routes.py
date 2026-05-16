"""Tests humo para los blueprints. Ejecutar con: pytest -q"""
import os
import sys

# Permite ejecutar pytest desde la raíz del proyecto
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import pytest

from app import create_app


@pytest.fixture
def client():
    app = create_app()
    app.config.update(TESTING=True)
    with app.test_client() as c:
        yield c


def test_health(client):
    r = client.get("/api/health")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ok"


def test_overview_renders(client):
    r = client.get("/")
    # Aceptamos 200 incluso si Prometheus no está disponible (handlea fallos)
    assert r.status_code == 200
    assert b"ITAC" in r.data


def test_metrics_renders(client):
    r = client.get("/metrics/")
    assert r.status_code == 200
    assert b"M" in r.data  # contiene "Métricas"
