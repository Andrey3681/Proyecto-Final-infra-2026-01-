// Lógica de la página /metrics — consulta nuestro endpoint /api y dibuja con Chart.js
(function () {
  const COLORS = [
    '#0B3D91', '#F39200', '#10B981', '#EF4444', '#3B82F6',
    '#8B5CF6', '#EC4899', '#14B8A6', '#F59E0B', '#6366F1',
    '#A855F7', '#22C55E'
  ];

  const charts = {};

  async function fetchSeries(expr, minutes) {
    const url = `/api/metrics/query_range?expr=${encodeURIComponent(expr)}&minutes=${minutes}&step=15`;
    const res = await fetch(url, { headers: { 'Accept': 'application/json' } });
    if (!res.ok) throw new Error('HTTP ' + res.status);
    return res.json();
  }

  function buildChart(canvas, datasets, unit) {
    const ctx = canvas.getContext('2d');

    const colored = datasets.map((d, i) => ({
      label: d.label,
      data: d.data,
      borderColor: COLORS[i % COLORS.length],
      backgroundColor: COLORS[i % COLORS.length] + '22',
      borderWidth: 2,
      pointRadius: 0,
      pointHoverRadius: 4,
      tension: 0.25,
      fill: datasets.length === 1
    }));

    return new Chart(ctx, {
      type: 'line',
      data: { datasets: colored },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { mode: 'index', intersect: false },
        plugins: {
          legend: {
            display: datasets.length > 1,
            labels: { boxWidth: 12, font: { size: 11 } }
          },
          tooltip: {
            callbacks: {
              label: function (ctx) {
                const v = ctx.parsed.y;
                if (v === null || v === undefined) return ctx.dataset.label;
                return ctx.dataset.label + ': ' + (Math.round(v * 100) / 100) + ' ' + unit;
              }
            }
          }
        },
        scales: {
          x: {
            type: 'time',
            time: { displayFormats: { minute: 'HH:mm', second: 'HH:mm:ss' } },
            ticks: { maxTicksLimit: 8, font: { size: 10 } }
          },
          y: {
            beginAtZero: true,
            ticks: {
              font: { size: 10 },
              callback: function (v) { return v + ' ' + unit; }
            }
          }
        }
      }
    });
  }

  async function loadChart(canvas, minutes) {
    const expr = canvas.dataset.expr;
    const unit = canvas.dataset.unit || '';
    try {
      const json = await fetchSeries(expr, minutes);
      if (charts[canvas.id]) {
        charts[canvas.id].destroy();
      }
      charts[canvas.id] = buildChart(canvas, json.datasets, unit);
    } catch (err) {
      console.error('Error cargando', canvas.id, err);
      const ctx = canvas.getContext('2d');
      ctx.font = '14px sans-serif';
      ctx.fillStyle = '#EF4444';
      ctx.fillText('Error al obtener datos: ' + err.message, 10, 30);
    }
  }

  async function refreshAll() {
    const minutes = parseInt(document.getElementById('range-select').value, 10);
    const canvases = document.querySelectorAll('canvas[data-expr]');
    for (const c of canvases) {
      await loadChart(c, minutes);
    }
    const lu = document.getElementById('last-update');
    if (lu) lu.textContent = new Date().toLocaleTimeString();
  }

  window.initMetricsPage = function () {
    document.getElementById('refresh-btn').addEventListener('click', refreshAll);
    document.getElementById('range-select').addEventListener('change', refreshAll);
    refreshAll();
    // Auto-refresh cada 30 s
    setInterval(refreshAll, 30000);
  };
})();
