"""Verificación reproducible: datos, GUT y paquete aislado. Requiere Godot y GUT."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent


# Tope de cada paso; el trabajo de CI tiene el suyo, de 10 min.
TIMEOUT_S = 300
# Procesos de GUT a la vez: de corrido, la suite ya tarda casi 5 min.
GUT_SHARDS = 3


def run(args, cwd=ROOT):
    result = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=TIMEOUT_S)
    print(result.stdout, end="")
    if result.returncode or "SCRIPT ERROR:" in result.stdout or "\nERROR:" in result.stdout:
        raise SystemExit(result.returncode or 1)


def run_tests():
    """Todas las pruebas, repartidas por turnos; cada proceso debe correr las que le tocan."""
    settings = json.loads((ROOT / "game/.gutconfig.json").read_text())
    files = sorted((ROOT / "game/tests").glob("test_*.gd"))
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(GUT_SHARDS) as pool:
        def shard(index):
            mine = files[index::GUT_SHARDS]
            config = Path(folder) / f"gut_{index}.json"
            config.write_text(json.dumps({
                **settings, "dirs": [], "tests": [f"res://tests/{file.name}" for file in mine]}))
            # Cada proceso con su propio `user://` (Linux y Windows): así no se pisan los archivos.
            data = str(Path(folder) / f"data_{index}")
            Path(data).mkdir()
            env = {**os.environ, "XDG_DATA_HOME": data, "APPDATA": data}
            # --fixed-fps: cada fotograma avanza 1/60 s sin esperar al reloj; las pruebas de rutas
            # simulan minutos en segundos y el resultado no depende de la carga de la CPU.
            result = subprocess.run(
                ["godot", "--headless", "--fixed-fps", "60", "--path", "game", "--script",
                 "addons/gut/gut_cmdln.gd", f"-gconfig={config}", "-gexit"],
                cwd=ROOT, env=env, text=True, stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT, timeout=TIMEOUT_S)
            return len(mine), result

        failed = False
        for expected, result in pool.map(shard, range(GUT_SHARDS)):
            print(result.stdout, end="")
            ran = re.search(r"Scripts\s+(\d+)", result.stdout)
            if ran is None or int(ran.group(1)) != expected:
                print(f"FALLO: se esperaban {expected} archivos de prueba en este proceso.")
                failed = True
            failed |= bool(result.returncode) or "SCRIPT ERROR:" in result.stdout \
                or "\nERROR:" in result.stdout
    if failed:
        raise SystemExit(1)


run([sys.executable, "scripts/validate_data.py"])
run([sys.executable, "scripts/prepare_data.py"])
run(["godot", "--headless", "--editor", "--path", "game", "--quit"])
run_tests()
with tempfile.TemporaryDirectory() as directory:
    package = str(Path(directory) / "purga.pck")
    run(["godot", "--headless", "--path", "game", "--export-pack", "Linux", package])
    run(["godot", "--headless", "--main-pack", package, "--quit-after", "5"], cwd=directory)
print("PASS: datos, GUT y arranque del paquete aislado.")
