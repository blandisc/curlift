import Foundation

/// Las instrucciones que el usuario copia y pega en su IA. El texto en español es el del doc, tal cual, más dos reglas
/// opcionales (tipos de serie y RPE) que el lector también entiende. En inglés las claves del JSON siguen en español: es el
/// formato.
public enum Cenit1Prompt {
    public static func text(english: Bool) -> String { english ? englishText : spanish }

    static let example = """
    {
      "formato": "cenit-1",
      "nombre": "Nombre del plan",
      "semanas": 12,
      "descarga": [8],
      "dias": [
        {
          "nombre": "Empuje A",
          "tipo": "empuje",
          "ejercicios": [
            {
              "nombre": "Press banca",
              "series": 4,
              "reps": "6",
              "peso_kg": 100,
              "descanso_s": 180,
              "progresion": "lineal",
              "incremento_kg": 2.5,
              "superserie_con": null,
              "nota": ""
            }
          ]
        }
      ]
    }
    """

    public static let spanish = """
    Eres mi entrenador personal. Arma mi plan de entrenamiento (o convierte el plan que te pegue abajo) y entrégalo SOLO como un bloque de código JSON con exactamente este formato, sin texto antes ni después.

    \(example)

    Reglas:
    - "tipo" es uno de: empuje, tiron, pierna, full, rapido.
    - "reps" es un número ("6") o un rango ("8-10").
    - "progresion" es una de: lineal (sube el peso si completas todo), doble (sube reps dentro del rango y luego peso), porcentaje (5/3/1, por % del máximo), reserva (por repeticiones en reserva).
    - Nombres de ejercicios en español, con su nombre común (por ejemplo "Press inclinado con mancuernas").
    - Si no sabes un dato (peso, descanso), omítelo. No inventes pesos.
    - Los pesos van en kilos en "peso_kg". Si el plan está en libras, usa "peso_lb" en su lugar.
    - Si dos ejercicios van en superserie, pon en "superserie_con" el nombre del otro.
    - Si es un solo día suelto y no un programa, usa "semanas": 1 y "descarga": [].
    - Opcional: "rpe" (6 a 10) y, si las series no son todas iguales, "detalle": una lista de series con "tipo" (calentamiento, normal, fallo, drop, amrap, unilateral o tiempo), "reps", "peso_kg", "segundos", "lado" (izquierda, derecha o ambos) y "drops_kg".

    Mi objetivo, días por semana y equipo (o el plan a convertir):
    """

    static let englishText = """
    You are my personal trainer. Build my training plan (or convert the plan I paste below) and deliver it ONLY as a JSON code block with exactly this format, with no text before or after. Keep the keys exactly as they are, in Spanish.

    \(example)

    Rules:
    - "tipo" is one of: empuje (push), tiron (pull), pierna (legs), full, rapido (quick).
    - "reps" is a number ("6") or a range ("8-10").
    - "progresion" is one of: lineal (add weight when you complete every set), doble (add reps within the range, then weight), porcentaje (5/3/1, by % of your max), reserva (by reps in reserve).
    - Exercise names in English, with their common name (for example "Incline dumbbell press").
    - If you don't know a value (weight, rest), leave it out. Don't make up weights.
    - Weights go in kilograms in "peso_kg". If the plan is in pounds, use "peso_lb" instead.
    - If two exercises are a superset, put the other one's name in "superserie_con".
    - If it's a single day and not a program, use "semanas": 1 and "descarga": [].
    - Optional: "rpe" (6 to 10) and, if the sets aren't all the same, "detalle": a list of sets with "tipo" (calentamiento, normal, fallo, drop, amrap, unilateral or tiempo), "reps", "peso_kg", "segundos", "lado" (izquierda, derecha or ambos) and "drops_kg".

    My goal, days per week and equipment (or the plan to convert):
    """
}
