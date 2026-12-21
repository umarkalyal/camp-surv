# Run the Project on Windows

These are run commands only. They assume the project is already set up,
`backend\.env` and the database are configured, and the root `.venv` exists.
Use two PowerShell windows.

## 1. Start PostgreSQL

Check that the PostgreSQL service is running:

```powershell
Get-Service | Where-Object { $_.Name -like 'postgresql*' }
```

If it is stopped, start the service from an elevated PowerShell:

```powershell
$pgService = Get-Service |
    Where-Object { $_.Name -like 'postgresql*' } |
    Select-Object -First 1
if ($pgService -and $pgService.Status -ne 'Running') {
    Start-Service -Name $pgService.Name
}
```

## 2. Run the Django backend

In the first PowerShell window:

```powershell
Set-Location D:\fyp\camp-surv
```

If PowerShell blocks venv activation, run this command once in that window:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

Then activate the venv and start Django:

```powershell
.\.venv\Scripts\Activate.ps1
python backend\manage.py runserver
```

Leave this window open. The API runs at `http://127.0.0.1:8000/`.

## 3. Run the Flutter app

In the second PowerShell window:

```powershell
Set-Location D:\fyp\camp-surv\frontend
flutter run -d chrome --dart-define=API_BASE=http://127.0.0.1:8000
```

Leave this window open while using the app. Press `q` in the Flutter terminal
to stop it. To stop the backend, press `Ctrl+C` in its terminal.

Optional backend health check:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/health/
```
