"""Detalle de contenedores."""
from flask import Blueprint, render_template

from services.docker_client import DockerService

bp = Blueprint("services", __name__, url_prefix="/services")


@bp.route("/")
def list_services():
    docker_svc = DockerService()
    containers = docker_svc.list_containers()
    return render_template("services.html",
                           containers=containers,
                           docker_available=docker_svc.available)


@bp.route("/<name>/logs")
def container_logs(name):
    docker_svc = DockerService()
    logs = docker_svc.container_logs(name, tail=300)
    return render_template("container_logs.html", name=name, logs=logs)
