#!/usr/bin/env python3
"""Arma el juego chico de figuras de la Live Activity (pantalla bloqueada e isla).

La extensión de widgets no carga `CenitFigures` (las 1 690 imágenes, ~42 MB de PNG): solo necesita el encuadre
cerrado del inicio de cada ejercicio (el sombreado y la máscara del equipo), que es lo que dibuja `ExerciseImage`
debajo de 56 pt y sin animar. Este script deja en `CenitActivityUI/Resources/FigurasCerradas.xcassets` un imageset por
imagen con su `Contents.json` y el PNG como enlace simbólico al de `CenitFigures` (no se duplican en git), y escribe
la lista de claves en `ActivityFigureCatalog.swift`.

Se corre después de regenerar las figuras (`ios/Tools/CenitFiguras`):

    python3 ios/scripts/figuras-widget.py

`ActivityFigureTests` (CenitActivity) falla si el juego chico se queda atrás de `CenitFigures`.
"""
import json
import os
import pathlib
import shutil

IOS = pathlib.Path(__file__).resolve().parent.parent
FUENTE = IOS / "Packages/CenitDesign/Sources/CenitFigures/Figuras.xcassets"
UI = IOS / "Packages/CenitActivity/Sources/CenitActivityUI"
DESTINO = UI / "Resources/FigurasCerradas.xcassets"
LISTA = UI / "ActivityFigureCatalog.swift"
SUFIJOS = ("-inicio-cerrado", "-inicio-cerrado-equipo")


def main() -> None:
    claves = sorted(
        p.name[len("figura-"):-len("-inicio-cerrado.imageset")]
        for p in FUENTE.glob("figura-*-inicio-cerrado.imageset")
    )
    if DESTINO.exists():
        shutil.rmtree(DESTINO)
    DESTINO.mkdir(parents=True)
    (DESTINO / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    for clave in claves:
        for sufijo in SUFIJOS:
            nombre = f"figura-{clave}{sufijo}"
            origen = FUENTE / f"{nombre}.imageset"
            png = origen / f"{nombre}.png"
            if not png.exists():
                raise SystemExit(f"Falta {png}")
            carpeta = DESTINO / f"{nombre}.imageset"
            carpeta.mkdir()
            shutil.copyfile(origen / "Contents.json", carpeta / "Contents.json")
            (carpeta / png.name).symlink_to(os.path.relpath(png, carpeta))
    filas = "\n".join(f'        "{c}",' for c in claves)
    LISTA.write_text(
        "// Generado por ios/scripts/figuras-widget.py. No se edita a mano: se vuelve a generar.\n\n"
        "/// Las claves de ejercicio con figura en el juego chico de la Live Activity (`FigurasCerradas.xcassets`).\n"
        "enum ActivityFigureCatalog {\n"
        "    static let keys: Set<String> = [\n"
        f"{filas}\n"
        "    ]\n"
        "}\n"
    )
    print(f"{len(claves)} figuras ({len(claves) * len(SUFIJOS)} imágenes) en {DESTINO.relative_to(IOS)}")


if __name__ == "__main__":
    main()
