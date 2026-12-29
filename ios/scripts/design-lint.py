#!/usr/bin/env python3
"""La guardia del sistema de diseño de Cénit.

Busca en el código de la app (Cenit, CenitWatch) y de CenitDesign lo que el sistema no permite: letra por estilo crudo,
números sueltos en espacios, rellenos, radios y medidas, cuentas con tokens y colores sin token. Las reglas viven en
`design-lint-rules.json` (las mismas que usa la prueba `CenitTests/DesignLintTests.swift`).

Como la app todavía no está migrada, cada archivo tiene su deuda anotada en `design-lint-baseline.json`. La deuda solo
puede bajar: falla si un archivo sube en alguna regla o si aparece un archivo nuevo con deuda.

Uso (desde cualquier carpeta):
    python3 ios/scripts/design-lint.py                 revisa contra la línea base (sale con 1 si algo subió)
    python3 ios/scripts/design-lint.py --update        baja la línea base a lo que hay hoy (no deja subir)
    python3 ios/scripts/design-lint.py --file RUTA     lista cada línea con deuda de un archivo (ruta desde ios/)
    python3 ios/scripts/design-lint.py --report        la deuda por zona de migración, en Markdown
    python3 ios/scripts/design-lint.py --self-test     prueba las reglas con sus ejemplos

Una línea legítima fuera del sistema lleva el marcador al final, con su motivo:
    .frame(width: 51, height: 31) // diseño: libre — la medida del interruptor de iOS
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

IOS = Path(__file__).resolve().parent.parent
RULES_PATH = IOS / "scripts" / "design-lint-rules.json"
BASELINE_PATH = IOS / "scripts" / "design-lint-baseline.json"
MISSING_REASON = "marcador-sin-motivo"

# Las zonas de la migración. Un archivo es de la primera zona cuyo prefijo coincide. Los de CenitDesign van con la zona que
# más los usa.
ZONES = [
    ("A", "Sesión, Fin y reloj", [
        "Cenit/Features/Sesion/", "Cenit/Features/Fin/", "CenitWatch/", "Cenit/App/SessionMiniBar",
        "Packages/CenitDesign/Sources/CenitDesign/Watch/",
        *[f"Packages/CenitDesign/Sources/CenitDesign/Components/{n}.swift" for n in (
            "ActivityPlate", "SessionControls", "SetNumber", "SetDot", "Plate", "RestTicks", "PulseCurve",
            "StrengthRuler", "MiniBar", "SheetPieces", "DotRow", "ShareCard", "AgregadosPieces", "SegmentBar")],
    ]),
    ("B", "Hoy, Entrenar, Programa, Importar y Progreso", [
        "Cenit/Features/Hoy/", "Cenit/Features/Entrenar/", "Cenit/Features/Programa/", "Cenit/Features/Importar/",
        "Cenit/Features/Progreso/",
        *[f"Packages/CenitDesign/Sources/CenitDesign/Components/{n}.swift" for n in (
            "ProgressCharts", "ProgressPieces", "ProgramPieces", "WeekCharts", "WeekStrip", "SunPieces", "Stage",
            "Shelf", "LadderPieces", "ProportionalHStack", "MonthStreakGrid", "StreakHeatmap", "TickStack", "CenitCurve")],
    ]),
    ("C", "Biblioteca, Ficha, Historial, Tú, Ajustes, Asistente, Inicio, Nuevo ejercicio, Chat, App y el resto", [""]),
]


def zone_of(path: str) -> str:
    for zone, _, prefixes in ZONES:
        if any(path.startswith(p) for p in prefixes):
            return zone
    return "C"


def load_rules() -> dict:
    data = json.loads(RULES_PATH.read_text(encoding="utf-8"))
    for rule in data["reglas"]:
        rule["regex"] = re.compile(rule["patron"])
        # Regla de ventana: `patron` abre y `despues` es lo que no puede venir en sus siguientes `ventana` renglones
        # (hasta el siguiente `Text(`). Sirve para lo que se escribe en varios renglones (`Text(nombre)` y, abajo,
        # `.lineLimit(1)`).
        if "despues" in rule:
            rule["after"] = re.compile(rule["despues"])
    return data


def strip_comment(line: str) -> str:
    """Quita el comentario de una línea (lo que sigue a // fuera de una cadena)."""
    in_string = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_string:
            i += 2
            continue
        if c == '"':
            in_string = not in_string
        elif not in_string and line.startswith("//", i):
            return line[:i]
        i += 1
    return line


def marker_state(line: str, marker: str) -> str | None:
    """None sin marcador; 'ok' con motivo; 'sin-motivo' si falta el porqué."""
    idx = line.find(marker)
    if idx < 0 or "//" not in line[:idx]:
        return None
    reason = line[idx + len(marker):].strip(" \t—–-:()")
    return "ok" if len(reason) >= 3 else "sin-motivo"


def applies(rule: dict, path: str | None) -> bool:
    """Una regla con `solo_en` vale solo para las rutas que empiezan así (None: el ejemplo de una prueba, siempre)."""
    only = rule.get("solo_en")
    return path is None or not only or any(path.startswith(p) for p in only)


# Segunda pasada de medidas. No resuelve expresiones Swift arbitrarias. Solo sigue
# valores numéricos directos y sus alias dentro del ámbito de llaves que los declara.
_NUMBER = r"-?\d[\d_]*(?:\.\d[\d_]*)?"
_VALUE = rf"(?:{_NUMBER}|[a-zA-Z_]\w*)"
_TRIVIA = re.compile(r'//[^\n]*|/\*.*?\*/|""".*?"""|"(?:\\.|[^"\\])*"', re.DOTALL)
_EVENTS = re.compile(
    r'(?P<brace>[{}])'
    r'|\b(?P<binding>let|var)\s+(?P<name>[a-zA-Z_]\w*)'
    r'(?:\s*:\s*(?:CGFloat|Double|Float|Int))?'
    rf'(?:\s*=\s*(?P<assigned>{_VALUE})(?=[ \t]*(?://|[;}}\n]|$)))?'
    r'|(?P<prefix>\.padding\s*\(\s*(?:(?:\.\w+|\[[.\w,\s]+\])\s*,\s*)?'
    r'|\.cornerRadius\s*\(\s*'
    r'|\b(?:spacing|[A-Za-z]*Radius|width|height|minWidth|minHeight|maxWidth|maxHeight|idealWidth|idealHeight)\s*:\s*)'
    rf'(?P<value>{_VALUE})(?=\s*[,\)])', re.DOTALL
)


_CLOSURE_ARGS = re.compile(
    r"\s*(?:\[[^\[\]{}]*\]\s*)?(?:\(([^(){}]*)\)|([\w]+(?:\s*,\s*\w+)*))"
    r"\s*(?:->\s*[\w.<>?]+\s*)?\bin\b"
)


def frame_argument(text: str, pos: int) -> bool:
    """Busca la llamada dueña de la etiqueta, saltando expresiones anidadas ya cerradas."""
    depth = 0
    for i in range(pos - 1, -1, -1):
        if text[i] in ")]}":
            depth += 1
        elif text[i] in "([{":
            if depth == 0:
                return text[i] == "(" and text[:i].rstrip().endswith(".frame")
            depth -= 1
    return False


def extra_measures(text: str, lines: list[str], rules: dict):
    """Reutiliza los límites de las reglas actuales, incluso al partir la llamada."""
    by_id = {rule["id"]: rule for rule in rules["reglas"]}
    if "relleno-numero" not in by_id:
        return
    scopes = [{}]
    line = 0
    pos = 0

    def resolve(value):
        if not value:
            return None
        if re.fullmatch(_NUMBER, value):
            return value.replace("_", "")
        return next((s[value] for s in reversed(scopes) if value in s), None)

    # Tapar comentarios y cadenas preservando posiciones y saltos de línea.
    # Un comentario entre la etiqueta y el argumento no cambia la medida.
    text = _TRIVIA.sub(lambda match: re.sub(r"[^\n]", " ", match[0]), text)
    for m in _EVENTS.finditer(text):
        line += text.count("\n", pos, m.start())
        pos = m.start()
        if m["brace"]:
            if m["brace"] == "{":
                scope = {}
                # El parámetro de la clausura oculta al alias exterior solo dentro de sus llaves.
                args = _CLOSURE_ARGS.match(text, m.end())
                if args:
                    for arg in (args[1] or args[2] or "").split(","):
                        names = arg.partition(":")[0].split()
                        if names:
                            scope[names[-1]] = None
                scopes.append(scope)
            elif len(scopes) > 1:
                scopes.pop()
            continue
        if m["name"]:
            # Las propiedades de componentes y los @ScaledMetric no son
            # alias locales. Una propiedad estática puede compartir el nombre
            # con el valor escalado de instancia.
            start = text.rfind("\n", 0, pos) + 1
            modifiers = text[start:pos]
            if re.search(r"\bstatic\s+$", modifiers):
                continue
            stored = re.search(r"\b(?:private|public|fileprivate|internal|ScaledMetric)\b", modifiers)
            # Solo las constantes mantienen su valor conocido. Una variable puede cambiar
            # antes de llegar a la vista, pero sigue ocultando un alias del mismo nombre.
            immutable = m["binding"] == "let" and not stored
            scopes[-1][m["name"]] = resolve(m["assigned"]) if immutable else None
            continue
        value = resolve(m["value"])
        if value is None:
            continue
        prefix = re.sub(r"\s+", "", m["prefix"])
        if prefix.startswith(".padding"):
            rule_id = "relleno-numero"
        elif "Radius" in prefix:
            rule_id = "radio-numero"
        elif prefix == "spacing:":
            rule_id = "espacio-numero"
        else:
            # Limitar width/height a frame, sin confundirlos con CGSize o datos.
            if not frame_argument(text, pos):
                continue
            prefix = ".frame(" + prefix
            rule_id = "medida-numero"
        rule = by_id[rule_id]["regex"]
        end = line + m[0].count("\n")
        if any(marker_state(raw, rules["marcador"]) for raw in lines[line:end + 1]):
            continue
        if not rule.search(prefix + value):
            continue
        # Los literales en una sola línea ya los cuenta la primera pasada.
        if line == end and value == m["value"] and rule.search(strip_comment(lines[line])):
            continue
        yield end + 1, rule_id, lines[end].strip()


def scan_text(text: str, rules: dict, path: str | None = None) -> list[tuple[int, str, str]]:
    """Las faltas de un archivo: (línea, regla, texto). `path` va desde ios/."""
    found = []
    # `en_comentario`: la regla mira el renglón entero, comentario y marcador incluidos (la excepción prohibida del reloj).
    raw_rules = [r for r in rules["reglas"] if applies(r, path) and r.get("en_comentario")]
    active = [r for r in rules["reglas"] if applies(r, path) and "after" not in r and not r.get("en_comentario")]
    windows = [r for r in rules["reglas"] if applies(r, path) and "after" in r]
    lines = text.splitlines()
    for number, raw in enumerate(lines, start=1):
        for rule in raw_rules:
            if rule["regex"].search(raw):
                found.append((number, rule["id"], raw.strip()))
        state = marker_state(raw, rules["marcador"])
        if state == "ok":
            continue
        if state == "sin-motivo":
            found.append((number, MISSING_REASON, raw.strip()))
            continue
        code = strip_comment(raw)
        if not code.strip():
            continue
        for rule in active:
            for _ in rule["regex"].finditer(code):
                found.append((number, rule["id"], raw.strip()))
        for rule in windows:
            if not rule["regex"].search(code):
                continue
            for offset in range(rule.get("ventana", 4) + 1):
                if number - 1 + offset >= len(lines):
                    break
                later = lines[number - 1 + offset]
                if offset and "Text(" in strip_comment(later):
                    break
                if marker_state(later, rules["marcador"]) == "ok":
                    break
                if rule["after"].search(strip_comment(later)):
                    found.append((number, rule["id"], raw.strip()))
                    break
    found.extend(extra_measures(text, lines, rules))
    return found


def swift_files(rules: dict) -> list[Path]:
    files = []
    for folder in rules["carpetas"]:
        files.extend(sorted((IOS / folder).rglob("*.swift")))
    exempt = rules["exentas"]
    return [f for f in files if not any(str(f.relative_to(IOS)).startswith(e) for e in exempt)]


def scan_all(rules: dict) -> dict[str, dict[str, int]]:
    counts: dict[str, dict[str, int]] = {}
    for path in swift_files(rules):
        rel = str(path.relative_to(IOS))
        per_rule: dict[str, int] = {}
        for _, rule_id, _ in scan_text(path.read_text(encoding="utf-8"), rules, rel):
            per_rule[rule_id] = per_rule.get(rule_id, 0) + 1
        if per_rule:
            counts[rel] = dict(sorted(per_rule.items()))
    return counts


def load_baseline() -> dict[str, dict[str, int]]:
    if not BASELINE_PATH.exists():
        return {}
    return json.loads(BASELINE_PATH.read_text(encoding="utf-8"))["archivos"]


def write_baseline(counts: dict[str, dict[str, int]]) -> None:
    """Un archivo por línea, en orden, para que los cambios de dos agentes casi nunca choquen."""
    total = sum(sum(v.values()) for v in counts.values())
    lines = [
        "{",
        '  "_comentario": "Deuda del sistema de diseño por archivo y regla. Solo puede bajar. Se regenera con '
        'python3 ios/scripts/design-lint.py --update.",',
        f'  "total": {total},',
        '  "archivos": {',
    ]
    items = sorted(counts.items())
    for i, (path, per_rule) in enumerate(items):
        comma = "," if i < len(items) - 1 else ""
        lines.append(f"    {json.dumps(path, ensure_ascii=False)}: {json.dumps(per_rule, ensure_ascii=False)}{comma}")
    lines += ["  }", "}", ""]
    BASELINE_PATH.write_text("\n".join(lines), encoding="utf-8")


def compare(current, baseline) -> list[str]:
    """Lo que subió (falla) contra la línea base."""
    problems = []
    for path, per_rule in sorted(current.items()):
        base = baseline.get(path)
        if base is None:
            problems.append(f"{path}: archivo nuevo con deuda {per_rule} (un archivo nuevo nace sin deuda)")
            continue
        for rule_id, n in per_rule.items():
            if n > base.get(rule_id, 0):
                problems.append(f"{path}: '{rule_id}' subió de {base.get(rule_id, 0)} a {n}")
    return problems


def self_test(rules: dict) -> list[str]:
    errors = []
    for rule in rules["reglas"]:
        if "after" in rule:
            # Los ejemplos de una regla de ventana son de varios renglones.
            only = {"reglas": [rule], "marcador": rules["marcador"]}
            for sample in rule["debe"]:
                if not scan_text(sample, only):
                    errors.append(f"{rule['id']}: no encontró «{sample}»")
            for sample in rule["no_debe"]:
                if scan_text(sample, only):
                    errors.append(f"{rule['id']}: encontró «{sample}» y no debía")
            continue
        for sample in rule["debe"]:
            if not rule["regex"].search(sample if rule.get("en_comentario") else strip_comment(sample)):
                errors.append(f"{rule['id']}: no encontró «{sample}»")
        for sample in rule["no_debe"]:
            if rule["regex"].search(sample if rule.get("en_comentario") else strip_comment(sample)):
                errors.append(f"{rule['id']}: encontró «{sample}» y no debía")
    marker = rules["marcador"]
    if marker_state(f".frame(width: 51) // {marker} — el interruptor de iOS", marker) != "ok":
        errors.append("el marcador con motivo no se reconoció")
    if marker_state(f".frame(width: 51) // {marker}", marker) != "sin-motivo":
        errors.append("el marcador sin motivo no se detectó")
    if strip_comment('Text("https://x") // .font(.title2)') != 'Text("https://x") ':
        errors.append("strip_comment no respeta las cadenas")
    # El CI ejecuta self_test antes de escanear el repositorio. Los ejemplos
    # pasan por ambas fases y exigen exactamente un aviso por infracción.
    examples = [
        (".padding(13)", ["relleno-numero"]),
        (".padding( // margen\n    13\n)", ["relleno-numero"]),
        ("let largo: CGFloat = 23\n.frame(width: /* ancho */ largo)", ["medida-numero"]),
        (".padding(\n    13\n)", ["relleno-numero"]),
        ("let aire: CGFloat = 13\nText(\"Serie\").padding(aire)", ["relleno-numero"]),
        ("let a = 7.5; let b = a; VStack(spacing: b) {}", ["espacio-numero"]),
        (".frame(\n    width: 32,\n    height: 12)", ["medida-numero"] * 2),
        ("let r = 5\n.cornerRadius(\n    r)", ["radio-numero"]),
        ("let gap: CGFloat = 13\nview.frame(width: max(a,b), height: gap)", ["medida-numero"]),
        ("let gap = 13\nview.frame(width: min(a, max(b, c)),\n height: gap)", ["medida-numero"]),
        ("let gap = 13\nview.frame(width: size(height: gap), height: h)", []),
        ('let gap: CGFloat = 13\nlet rows = tokens.map { gap in Text("x").padding(gap) }', []),
        ("let gap = 13\ntokens.map { (gap: CGFloat) in view.padding(gap) }\nview.padding(gap)", ["relleno-numero"]),
        ("let gap = 13\ntokens.map { i, gap in view.padding(gap) }", []),
        ("let gap = 13\ntokens.map { item in view.padding(gap) }", ["relleno-numero"]),
        ("let r = 5\n.frame(height: r)", ["medida-numero"]),
        ("let r = 5\n.frame(height: r) // diseño: libre — geometría de la gráfica", []),
        ("let a = CenitSpacing.group\n.padding(a)", []),
        ("let count = 13\nText(\"Serie\").padding(0)", []),
        ("let a = 9\nif ok { let a = CenitSpacing.item; view.padding(a) }", []),
        ("func f() { let a = 9 }\nfunc g() { view.padding(a) }", []),
        ("let a = 9\nlet size = CGSize(width: a, height: a)", []),
        ("let a = 9\n// .padding(a)\nText(\".padding(a)\")", []),
        ("let gap: CGFloat = 13; var x = gap; x = CenitSpacing.stack; view.padding(x)", []),
        ("let gap = 13\nif ok { var gap = ctx.margin; view.padding(gap) }\nview.padding(gap)", ["relleno-numero"]),
        ("let a = 9 * scale\n.frame(width: a)", []),
    ]
    for sample, expected in examples:
        actual = [key for _, key, _ in scan_text(sample, rules, "Cenit/Features/Hoy/Example.swift")]
        if actual != expected:
            errors.append(f"Medidas en «{sample}»: esperaba {expected}, recibió {actual}")
    return errors


def report(counts) -> str:
    rule_ids = [r["id"] for r in load_rules()["reglas"]] + [MISSING_REASON]
    out = []
    for zone, title, _ in ZONES:
        files = {p: c for p, c in counts.items() if zone_of(p) == zone}
        total = sum(sum(c.values()) for c in files.values())
        out.append(f"### Zona {zone} · {title}: {total} faltas en {len(files)} archivos\n")
        out.append("| Archivo | Total | " + " | ".join(r for r in rule_ids if any(r in c for c in files.values())) + " |")
        used = [r for r in rule_ids if any(r in c for c in files.values())]
        out.append("| --- | ---: | " + " | ".join("---:" for _ in used) + " |")
        for path, c in sorted(files.items(), key=lambda kv: -sum(kv[1].values())):
            out.append(f"| `{path}` | {sum(c.values())} | " + " | ".join(str(c.get(r, "")) for r in used) + " |")
        out.append("")
    return "\n".join(out)


def main() -> int:
    parser = argparse.ArgumentParser(description="La guardia del sistema de diseño de Cénit.")
    parser.add_argument("--update", action="store_true", help="baja la línea base a lo que hay hoy")
    parser.add_argument("--allow-increase", action="store_true", help="con --update, deja subir (solo la primera vez)")
    parser.add_argument("--file", help="lista las faltas de un archivo (ruta desde ios/)")
    parser.add_argument("--report", action="store_true", help="la deuda por zona, en Markdown")
    parser.add_argument("--self-test", action="store_true", help="prueba las reglas con sus ejemplos")
    args = parser.parse_args()

    rules = load_rules()
    errors = self_test(rules)
    if errors:
        print("Las reglas no pasan sus ejemplos:\n  " + "\n  ".join(errors))
        return 1
    if args.self_test:
        print("Las reglas pasan sus ejemplos.")
        return 0

    if args.file:
        path = IOS / args.file
        for number, rule_id, text in scan_text(path.read_text(encoding="utf-8"), rules, args.file):
            print(f"{args.file}:{number}: [{rule_id}] {text}")
        return 0

    current = scan_all(rules)
    if args.report:
        print(report(current))
        return 0

    baseline = load_baseline()
    problems = compare(current, baseline)
    if args.update:
        if problems and not args.allow_increase:
            print("No se baja la línea base: algo subió.\n  " + "\n  ".join(problems))
            return 1
        write_baseline(current)
        print(f"Línea base: {sum(sum(c.values()) for c in current.values())} faltas en {len(current)} archivos.")
        return 0

    if problems:
        print("La guardia del sistema de diseño encontró deuda nueva:\n  " + "\n  ".join(problems))
        print("Usa los roles y las recetas, nunca un número suelto, o, si es legítimo, el marcador "
              f"«// {rules['marcador']} — motivo». Detalle: python3 ios/scripts/design-lint.py --file RUTA")
        return 1
    lower = [p for p in baseline if sum(current.get(p, {}).values()) < sum(baseline[p].values())]
    total = sum(sum(c.values()) for c in current.values())
    print(f"Sin deuda nueva. Hoy: {total} faltas en {len(current)} archivos.")
    if lower:
        print(f"{len(lower)} archivos bajaron: fija la mejora con --update.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
