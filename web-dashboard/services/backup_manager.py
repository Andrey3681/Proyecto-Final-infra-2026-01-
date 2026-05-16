"""Listado de backups y disparador manual."""
import os
import subprocess
from datetime import datetime
from pathlib import Path


class BackupManager:
    def __init__(self, backup_dir: str):
        self.backup_dir = Path(backup_dir)

    def list_backups(self) -> dict[str, list[dict]]:
        sections = {"db": [], "files": []}
        for kind in sections:
            d = self.backup_dir / kind
            if not d.exists():
                continue
            for f in sorted(d.iterdir(), reverse=True):
                if not f.is_file():
                    continue
                stat = f.stat()
                sections[kind].append({
                    "name": f.name,
                    "size_bytes": stat.st_size,
                    "size_human": self._human_size(stat.st_size),
                    "mtime": datetime.fromtimestamp(stat.st_mtime).isoformat(timespec="seconds"),
                    "path": str(f),
                })
        return sections

    def run_backup(self) -> tuple[bool, str]:
        """Lanza scripts/backup.sh fuera del contenedor.
        Sólo funciona si el script existe en el path montado.
        """
        script = "/opt/itac/scripts/backup.sh"
        if not os.path.exists(script):
            return False, "El script de backup no está disponible desde el contenedor."
        try:
            # El contenedor no debería tener sudo; el backup debe disparar el script
            # desde el host (vía cron, o desde un terminal con sudo). Aquí solo
            # devolvemos un mensaje informativo.
            return False, (
                "Por seguridad, el backup manual debe ejecutarse desde el host: "
                "'sudo bash /opt/itac/scripts/backup.sh' o 'sudo make backup'."
            )
        except subprocess.SubprocessError as e:
            return False, str(e)

    @staticmethod
    def _human_size(n: int) -> str:
        for unit in ("B", "KB", "MB", "GB", "TB"):
            if n < 1024:
                return f"{n:.1f} {unit}"
            n /= 1024
        return f"{n:.1f} PB"
