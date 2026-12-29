#!/bin/zsh
# Corre pruebas del iPhone con la app en inglés, y falla si la app no quedó en inglés.
#
#   ios/scripts/pruebas-en-ingles.sh <simulador> <carpeta de compilación> <clases de CenitTests…>
#
# Antes: `PROYECTO=CenitDia ios/scripts/compilar-pruebas.sh Cenit <carpeta>`. El esquema trae el español fijo y por eso
# `-testLanguage en` no hace nada: aquí se cambia en una copia del archivo que arranca las pruebas.
set -euo pipefail
[[ $# -ge 3 ]] || { sed -n '2,7p' "$0"; exit 2; }
I=$1; D=$2; shift 2
R=$(ls -t "$D"/Build/Products/Cenit_iphonesimulator*.xctestrun | head -1); X="$D/Build/Products/Cenit-en-ingles.xctestrun"
trap 'rm -f "$X"' EXIT
python3 - "$R" "$X" <<'P'
import plistlib, sys
run = plistlib.load(open(sys.argv[1], "rb"))
changed = 0
def english(node):
    global changed
    if isinstance(node, dict):
        for key, value in node.items():
            if key == "TestLanguage": node[key] = "en"; changed += 1
            elif key == "TestRegion": node[key] = "US"
            elif key == "CommandLineArguments":
                for i, argument in enumerate(value[:-1]):
                    if argument == "-AppleLanguages": value[i + 1] = "(en)"
                    if argument == "-AppleLocale": value[i + 1] = "en_US"
            else: english(value)
    elif isinstance(node, list):
        for value in node: english(value)
english(run)
if not changed: sys.exit("No encontré el idioma en el archivo que arranca las pruebas; no corro nada.")
plistlib.dump(run, open(sys.argv[2], "wb"))
P
export TEST_RUNNER_CENIT_IDIOMA=en
xcodebuild test-without-building -xctestrun "$X" -destination "platform=iOS Simulator,id=$I" -derivedDataPath "$D" \
  -parallel-testing-enabled NO -only-testing:CenitTests/RunLanguageTests "${@/#/-only-testing:CenitTests/}"
