"""Cliente fino para la API HTTP de Prometheus con caché en memoria."""
import time
from typing import Any

import requests


class PromCache:
    def __init__(self, ttl_seconds: int = 10):
        self.ttl = ttl_seconds
        self._store: dict[str, tuple[float, Any]] = {}

    def get(self, key: str):
        item = self._store.get(key)
        if not item:
            return None
        ts, value = item
        if time.time() - ts > self.ttl:
            self._store.pop(key, None)
            return None
        return value

    def set(self, key: str, value: Any):
        self._store[key] = (time.time(), value)


class PrometheusClient:
    """Wrapper minimalista de la API v1 de Prometheus."""

    def __init__(self, base_url: str, timeout: float = 3.0):
        self.base_url = base_url.rstrip("/")
        self.timeout = timeout
        self.cache = PromCache(ttl_seconds=10)

    # --- API pública -----------------------------------------------------
    def query(self, expr: str) -> dict:
        """Ejecuta una consulta instantánea."""
        cached = self.cache.get(f"q:{expr}")
        if cached is not None:
            return cached
        try:
            r = requests.get(
                f"{self.base_url}/api/v1/query",
                params={"query": expr},
                timeout=self.timeout,
            )
            data = r.json() if r.ok else {"status": "error", "data": {}}
        except requests.RequestException as exc:
            data = {"status": "error", "errorType": "transport", "error": str(exc)}
        self.cache.set(f"q:{expr}", data)
        return data

    def query_range(self, expr: str, start: float, end: float, step: int = 15) -> dict:
        """Consulta serie temporal."""
        cache_key = f"qr:{expr}:{int(start)}:{int(end)}:{step}"
        cached = self.cache.get(cache_key)
        if cached is not None:
            return cached
        try:
            r = requests.get(
                f"{self.base_url}/api/v1/query_range",
                params={"query": expr, "start": start, "end": end, "step": step},
                timeout=self.timeout,
            )
            data = r.json() if r.ok else {"status": "error", "data": {}}
        except requests.RequestException as exc:
            data = {"status": "error", "errorType": "transport", "error": str(exc)}
        self.cache.set(cache_key, data)
        return data

    def is_up(self, job: str) -> bool:
        """Devuelve True si el job indicado tiene `up == 1`."""
        result = self.query(f'up{{job="{job}"}}')
        try:
            for sample in result["data"]["result"]:
                if sample["value"][1] == "1":
                    return True
        except (KeyError, IndexError, TypeError):
            pass
        return False
