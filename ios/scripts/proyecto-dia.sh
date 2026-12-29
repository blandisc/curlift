#!/bin/zsh
# El proyecto del día a día: `CenitDia.xcodeproj`, igual al de `project.yml` pero sin la app del reloj dentro, para no
# compilar el reloj en cada cambio del iPhone. Se genera en menos de un segundo y no se guarda en git: correrlo antes de
# compilar. Si tocaste el reloj, y siempre antes de entregar, se usa `Cenit.xcodeproj`.
set -euo pipefail
cd "${0:A:h}/.."
python3 - <<'P'
import re
s = open("project.yml").read()
s, reloj = re.subn(r"\n      - target: CenitWatch\n        embed: true", "", s, count=1)
s, nombre = re.subn(r"\Aname: Cenit\n", "name: CenitDia\n", s)
if not (reloj and nombre):
    raise SystemExit("project.yml cambió: revisa cómo se quita el reloj en proyecto-dia.sh")
open("project-dia.yml", "w").write(s)
P
xcodegen generate --spec project-dia.yml --use-cache --quiet
