"""Listado de backups + instrucciones para correrlo manualmente."""
from flask import Blueprint, current_app, jsonify, render_template, request

from services.backup_manager import BackupManager

bp = Blueprint("backups", __name__, url_prefix="/backups")


@bp.route("/")
def index():
    mgr = BackupManager(current_app.config["BACKUP_DIR"])
    sections = mgr.list_backups()
    return render_template("backups.html",
                           sections=sections,
                           backup_dir=current_app.config["BACKUP_DIR"])


@bp.route("/run", methods=["POST"])
def run_backup():
    mgr = BackupManager(current_app.config["BACKUP_DIR"])
    ok, msg = mgr.run_backup()
    if request.headers.get("Accept", "").startswith("application/json"):
        return jsonify({"ok": ok, "message": msg}), (200 if ok else 409)
    return render_template("backups.html",
                           sections=mgr.list_backups(),
                           message=msg,
                           message_ok=ok,
                           backup_dir=current_app.config["BACKUP_DIR"])
