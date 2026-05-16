"""Cliente Docker (vía socket montado read-only) para listar contenedores."""
from typing import Any

import docker
from docker.errors import DockerException


class DockerService:
    def __init__(self):
        try:
            self.client = docker.from_env()
        except DockerException:
            self.client = None

    @property
    def available(self) -> bool:
        return self.client is not None

    def list_containers(self) -> list[dict[str, Any]]:
        if not self.client:
            return []
        try:
            containers = self.client.containers.list(all=True)
        except DockerException:
            return []
        result = []
        for c in containers:
            try:
                state = c.attrs.get("State", {})
                health = state.get("Health", {}).get("Status", "n/a")
                started = state.get("StartedAt", "")
                ip = ""
                networks = c.attrs.get("NetworkSettings", {}).get("Networks", {})
                if "ITACNET" in networks:
                    ip = networks["ITACNET"].get("IPAddress", "")
                result.append({
                    "name": c.name,
                    "image": c.image.tags[0] if c.image.tags else c.image.short_id,
                    "status": c.status,
                    "health": health,
                    "started": started,
                    "ip": ip,
                    "ports": [
                        f"{k} → {v[0]['HostPort']}" if v else k
                        for k, v in (c.attrs.get("NetworkSettings", {})
                                       .get("Ports", {}) or {}).items()
                    ],
                })
            except Exception:
                continue
        return sorted(result, key=lambda x: x["name"])

    def container_logs(self, name: str, tail: int = 200) -> str:
        if not self.client:
            return "(docker no disponible)"
        try:
            c = self.client.containers.get(name)
            return c.logs(tail=tail).decode("utf-8", errors="replace")
        except DockerException as e:
            return f"(error: {e})"
