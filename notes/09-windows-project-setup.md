# Windows Setup and Test Guide

This guide sets up Campus Sentinel on Windows using PowerShell. It covers the
Django backend, PostgreSQL, Flutter frontend, and optional CPU-only ML
dependencies.

## 1. Install the required tools

Open PowerShell and check that Windows Package Manager is available:

```powershell
winget --version
```

Install Git, Python 3.12, and PostgreSQL:

```powershell
winget install --id Git.Git -e
winget install --id Python.Python.3.12 -e
winget install --id PostgreSQL.PostgreSQL -e --interactive
```

The PostgreSQL installer asks you to choose a password for the `postgres`
database user. Save that password; it is needed below. Close and reopen
PowerShell after installing Git and Python so their commands are on `PATH`.

Install Flutter's stable SDK with Git:

```powershell
New-Item -ItemType Directory -Force C:\src | Out-Null
git clone --branch stable https://github.com/flutter/flutter.git C:\src\flutter

$flutterBin = 'C:\src\flutter\bin'
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (-not (($userPath -split ';') | Where-Object { $_ -ieq $flutterBin })) {
    $newPath = if ([string]::IsNullOrWhiteSpace($userPath)) {
        $flutterBin
    } else {
        "$userPath;$flutterBin"
    }
    [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
}
$env:Path += ";$flutterBin"

git --version
py -3.12 --version
flutter --version
flutter doctor -v
```

The commands above install the Flutter SDK; `flutter doctor` may report
additional platform-specific tools:

- For the web app, use the installed Microsoft Edge browser (`-d edge` below).
- To build a Windows desktop app, install Visual Studio 2022 with the **Desktop
  development with C++** workload, then run `flutter doctor` again.
- To build for Android, install Android Studio and its Android SDK, then
  complete the Android setup steps reported by `flutter doctor`.

If Git or Python is already installed, skip its corresponding `winget install`
command.

## 2. Get the project

If the repository is already on this computer, open PowerShell in its root
folder and skip the clone command. Otherwise, clone it and enter the folder:

```powershell
Set-Location C:\src
git clone https://github.com/umarkalyal/camp-surv.git
Set-Location C:\src\camp-surv
```

If the repository is private or your clone URL differs, use the URL and
authentication method provided for your copy of the project.

The remaining commands assume the project root is the current directory.

## 3. Set up PostgreSQL

Check that PostgreSQL's Windows service is running:

```powershell
Get-Service | Where-Object { $_.Name -like 'postgresql*' }
```

If a PostgreSQL service is stopped, start it from an elevated PowerShell:

```powershell
$pgService = Get-Service |
    Where-Object { $_.Name -like 'postgresql*' } |
    Select-Object -First 1
if ($pgService -and $pgService.Status -ne 'Running') {
    Start-Service -Name $pgService.Name
}
```

Create the application database. `psql` prompts for the `postgres` password set
in the installer. Run this once; if the database already exists, skip it.

```powershell
psql -h localhost -U postgres -d postgres -c "CREATE DATABASE campus_surveillance;"
```

If PowerShell cannot find `psql`, add PostgreSQL's `bin` directory to PATH or
run `psql.exe` using its full path under
`C:\Program Files\PostgreSQL\<version>\bin`.

## 4. Set up the Django backend

Create a project virtual environment and install the backend's base packages.
These commands use the virtual environment's Python directly, so PowerShell
script activation policy does not need to be changed.

```powershell
Set-Location C:\src\camp-surv
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
```

Create the backend environment file:

```powershell
notepad backend\.env
```

Paste and save the following, replacing `<POSTGRES_PASSWORD>` with the
password chosen during PostgreSQL setup:

```dotenv
SECRET_KEY=local-development-only-change-before-deployment
DEBUG=True
ALLOWED_HOSTS=localhost,127.0.0.1
DB_NAME=campus_surveillance
DB_USER=postgres
DB_PASSWORD=<POSTGRES_PASSWORD>
DB_HOST=localhost
DB_PORT=5432
```

Apply database migrations and check the Django configuration:

```powershell
.\.venv\Scripts\python.exe backend\manage.py migrate
.\.venv\Scripts\python.exe backend\manage.py check
```

Optionally create an account for Django admin:

```powershell
.\.venv\Scripts\python.exe backend\manage.py createsuperuser
```

Start the backend in this PowerShell window:

```powershell
.\.venv\Scripts\python.exe backend\manage.py runserver
```

In a second PowerShell window, check the public health endpoint:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/health/
```

The response should contain `status : ok`. Django admin is at
`http://127.0.0.1:8000/admin/`.

## 5. Set up and test the Flutter frontend

In a second PowerShell window, from the project root:

```powershell
Set-Location C:\src\camp-surv\frontend
flutter pub get
flutter analyze
flutter test
```

`flutter analyze` and `flutter test` should complete without errors. The
current Flutter test is a placeholder smoke test.

With the backend still running, launch the frontend in Edge:

```powershell
flutter run -d edge --dart-define=API_BASE=http://127.0.0.1:8000
```

The API base defaults to `http://localhost:8000`; the command-line definition
above explicitly points the app at the local backend.

## 6. Optional: install ML dependencies for CPU only

The base `backend\requirements.txt` installs Django and its API/database
dependencies. YOLO/OpenCV packages are listed separately in
`backend\requirements-ml.txt`. If you need the detection features, first
install CPU-only PyTorch wheels, then install the optional ML requirements:

```powershell
Set-Location C:\src\camp-surv
.\.venv\Scripts\python.exe -m pip install torch torchvision --index-url https://download.pytorch.org/whl/cpu
.\.venv\Scripts\python.exe -m pip install -r backend\requirements-ml.txt
```

Verify that PyTorch is available and CUDA is not:

```powershell
.\.venv\Scripts\python.exe -c "import torch, torchvision, cv2, ultralytics; print('torch:', torch.__version__); print('torchvision:', torchvision.__version__); print('OpenCV:', cv2.__version__); print('Ultralytics:', ultralytics.__version__); print('CUDA available:', torch.cuda.is_available())"
```

`CUDA available: False` is expected for a CPU-only installation. The fight
detection endpoint also needs a compatible model file at
`backend\models\fight.pt` (or a `FIGHT_MODEL_PATH` override in `backend\.env`).
The repository's optional ML requirements do not provide that model file.

## 7. Common fixes

- **PowerShell says script execution is disabled:** this guide does not require
  activating the virtual environment; use `.\.venv\Scripts\python.exe` as shown.
- **Database connection refused:** confirm the PostgreSQL service is running,
  the database exists, and the `DB_*` values in `backend\.env` are correct.
- **`psql` is not recognized:** call `psql.exe` from the PostgreSQL `bin`
  directory or add that directory to PATH, then reopen PowerShell.
- **Flutter command not found:** reopen PowerShell after updating PATH, or run
  `C:\src\flutter\bin\flutter.bat`.
- **Flutter reports missing Windows build tools:** install Visual Studio 2022
  and its Desktop development with C++ workload if building the Windows
  desktop target. It is not needed to run the web app in Edge.

## References

- Existing project notes: [06-how-to-run.md](./06-how-to-run.md) and
  [07-testing-and-feature-status.md](./07-testing-and-feature-status.md).
- [Flutter installation documentation](https://docs.flutter.dev/install/manual)
- [PostgreSQL Windows downloads](https://www.postgresql.org/download/windows/)
