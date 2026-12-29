#!/bin/zsh
# Las pruebas de cómo se ve el reloj (el riel, los textos que no se cortan, nada encimado), sin simulador y optimizadas: miden la imagen
# punto por punto y sin optimizar tardan más de 20 minutos. Corre en el repo completo: varias leen el código de CenitWatch.
#
#   ios/scripts/pruebas-diseno-reloj.sh [filtro]      # por omisión, todas las que dicen «Watch»
set -euo pipefail
cd "${0:A:h}/../Packages/CenitDesign"
swift test -c release -Xswiftc -enable-testing --scratch-path "${SCRATCH:-.build/optimizado}" --filter "${1:-Watch}"
