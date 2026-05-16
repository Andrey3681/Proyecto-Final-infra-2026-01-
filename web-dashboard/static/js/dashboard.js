// Dashboard ITAC — utilidades globales
(function () {
  function pad(n) { return n < 10 ? '0' + n : n; }

  function updateClock() {
    const el = document.getElementById('clock');
    if (!el) return;
    const d = new Date();
    el.textContent =
      pad(d.getDate()) + '/' + pad(d.getMonth() + 1) + '/' + d.getFullYear() +
      ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes()) + ':' + pad(d.getSeconds());
  }
  setInterval(updateClock, 1000);
  document.addEventListener('DOMContentLoaded', updateClock);

  // Auto-refresh del overview cada 30s
  if (window.location.pathname === '/') {
    setTimeout(function () {
      window.location.reload();
    }, 30000);
  }
})();
