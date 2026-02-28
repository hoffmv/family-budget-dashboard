# Family Budget Dashboard

**Actual Budget + Debt Payoff Dashboard** — a single Docker deployment that combines [Actual Budget](https://actualbudget.org/) with a custom debt payoff strategy calculator.

One URL. Both tools. Always running.

## Features

- **Actual Budget** — full-featured envelope budgeting at `localhost:5006`
- **Debt Payoff Dashboard** — strategy comparison tool at `localhost:5006/debt/`
- **Three Strategies** — Snowball (lowest balance first), Avalanche (highest APR first), and Custom (drag-and-drop priority order)
- **Drag-and-Drop Strategy Builder** — reorder debts by priority with a draggable list
- **What-If Slider** — adjust monthly extra payment ($0–$5,000) and see results instantly
- **Payoff Timeline Chart** — balance-over-time visualization with Chart.js
- **Monthly Payment Waterfall** — see how each dollar is allocated across debts
- **3-Way Comparison** — side-by-side total interest, months, and payoff date for all strategies
- **Phone/Tablet Access** — accessible from any device on your local network
- **Desktop Shortcuts** — one-click Start and Stop shortcuts on Windows

## Architecture

```
localhost:5006
      │
   [nginx]
      ├── /          → Actual Budget (Node.js)
      └── /debt/     → Debt Dashboard (Flask + Gunicorn)

Docker Compose Stack:
  ┌─────────────────┐
  │   nginx:alpine   │  :5006 (only exposed port)
  └──┬──────────┬───┘
     │          │
  ┌──▼───┐  ┌──▼──────────┐
  │actual │  │    debt     │
  │server │  │  dashboard  │
  │:5006  │  │   :5007     │
  └──┬───┘  └─────────────┘
     │
  [actual-data volume]
```

## Quick Start

### Prerequisites

- **Windows 10/11** (64-bit)
- ~2 GB disk space
- Internet connection (first run only)

### Install

Right-click `install.ps1` → **Run with PowerShell**

The installer will:
1. Check for admin privileges (elevates if needed)
2. Install Docker Desktop if missing (+ WSL2)
3. Start Docker and wait for the daemon
4. Create the `actual-data` Docker volume
5. Build and start all containers
6. Create desktop shortcuts

### Use

- **Double-click "Family Budget"** on your desktop to start everything
- **Double-click "Stop Budget"** to shut down the services
- Or use the terminal:
  ```
  docker compose up -d      # start
  docker compose down       # stop
  ```

### Uninstall

Right-click `uninstall.ps1` → **Run with PowerShell**

You'll be asked whether to keep or delete your budget data. Docker Desktop is not removed.

## URLs

| Service | URL |
|---------|-----|
| Actual Budget | http://localhost:5006 |
| Debt Dashboard | http://localhost:5006/debt/ |
| Phone/Tablet | http://YOUR_IP:5006 |

Your local IP is shown at the end of `install.ps1`.

## Configuration

### Editing Debts

Edit `dashboard/debt_config.json` to update balances, APRs, or add/remove debts:

```json
{
  "debts": [
    {
      "id": "example-loan",
      "creditor": "Example Lender",
      "balance": 5000.00,
      "apr": 6.99,
      "min_payment": 150.00,
      "payment_account": "Checking",
      "excluded": false
    }
  ],
  "monthly_surplus": 1520.00
}
```

Changes take effect on the next page refresh (the config file is bind-mounted into the container).

Set `"excluded": true` to hide a debt from the dashboard without deleting it.

## Project Structure

```
actual-debt-dashboard/
├── install.ps1              # One-click installer
├── uninstall.ps1            # Uninstaller
├── docker-compose.yml       # 3-service stack
├── dashboard/
│   ├── Dockerfile           # Python 3.11 + gunicorn
│   ├── app.py               # Flask backend + payoff engine
│   ├── requirements.txt     # flask, gunicorn
│   ├── debt_config.json     # Your debt data (edit this)
│   └── templates/
│       └── index.html       # Dashboard frontend
├── nginx/
│   └── nginx.conf           # Reverse proxy config
├── launcher/
│   ├── start-budget.ps1     # Start services + open browser
│   ├── start-budget.vbs     # Hidden wrapper
│   ├── stop-budget.ps1      # Stop services
│   ├── stop-budget.vbs      # Hidden wrapper
│   └── create-shortcut.ps1  # Desktop shortcut creator
├── docs/
│   └── screenshots/
├── LICENSE
└── README.md
```

## Troubleshooting

### "Docker Desktop not found"
The installer will download and install Docker Desktop automatically. A reboot may be required for WSL2/Hyper-V. After rebooting, run `install.ps1` again.

### "Docker daemon did not start"
Open Docker Desktop manually, wait for it to finish loading, then run `install.ps1` again.

### Dashboard shows old balances
Edit `dashboard/debt_config.json` with current balances and refresh the page.

### Can't access from phone
Make sure your computer and phone are on the same Wi-Fi network. Use the IP address shown at the end of the install script (e.g., `http://192.168.1.100:5006`).

### Port 5006 already in use
If you had a standalone Actual Budget container, stop it first:
```
docker stop actual-budget
docker rm actual-budget
```
Then run `install.ps1`.

### Rebuilding after code changes
```
docker compose build --no-cache
docker compose up -d
```

## License

MIT — see [LICENSE](LICENSE).
