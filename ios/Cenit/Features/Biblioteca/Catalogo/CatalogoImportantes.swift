import Foundation
import CenitDesign

// Lo que un usuario de gimnasio echa en falta hoy (cruce con wger y free-exercise-db) y el cardio de fuera del gimnasio por
// tiempo (correr, caminar, ciclismo y nadar). Su figura llegó en la tanda 3. Los asistidos en máquina (dominadas y
// fondos) esperan: ahí más peso es más fácil y la progresión subiría al revés.
extension LibraryCatalog {
    static let important: [Extra] = [
        Extra(key: "standing-db-shoulder-press", name: "Press de hombro de pie con mancuernas",
              nameEN: "Standing dumbbell shoulder press", muscle: .shoulders, load: .dumbbells, secondary: [.triceps, .core]),
        Extra(key: "db-upright-row", name: "Remo al mentón con mancuernas", nameEN: "Dumbbell upright row", muscle: .shoulders,
              load: .dumbbells, secondary: [.back]),
        Extra(key: "band-pull-apart", name: "Apertura con banda", nameEN: "Band pull-apart", muscle: .shoulders,
              load: .bodyweight, secondary: [.back], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "cable-external-rotation", name: "Rotación externa en polea", nameEN: "Cable external rotation",
              muscle: .shoulders, load: .cable, unilateral: true),
        Extra(key: "pendlay-row", name: "Remo Pendlay", nameEN: "Pendlay row", muscle: .back, load: .barbell,
              secondary: [.biceps]),
        Extra(key: "db-deadlift", name: "Peso muerto con mancuernas", nameEN: "Dumbbell deadlift", muscle: .back,
              load: .dumbbells, secondary: [.glutes, .legs]),
        Extra(key: "bodyweight-squat", name: "Sentadilla sin peso", nameEN: "Bodyweight squat", muscle: .legs,
              load: .bodyweight, secondary: [.glutes], measure: .reps),
        Extra(key: "db-squat", name: "Sentadilla con mancuernas", nameEN: "Dumbbell squat", muscle: .legs, load: .dumbbells,
              secondary: [.glutes]),
        Extra(key: "captains-chair-knee-raise", name: "Elevación de rodillas en silla romana",
              nameEN: "Captain's chair knee raise", muscle: .core, load: .bodyweight, measure: .reps,
              equipment: "Silla romana", equipmentEN: "Captain's chair"),
        Extra(key: "alternating-db-curl", name: "Curl alterno con mancuernas", nameEN: "Alternating dumbbell curl",
              muscle: .biceps, load: .dumbbells),
        Extra(key: "air-bike", name: "Bicicleta de aire", nameEN: "Air bike", muscle: .cardio, load: .machine, measure: .time),
        Extra(key: "running", name: "Correr", nameEN: "Running", muscle: .cardio, load: .bodyweight, measure: .time),
        Extra(key: "walking", name: "Caminar", nameEN: "Walking", muscle: .cardio, load: .bodyweight, measure: .time),
        Extra(key: "cycling", name: "Ciclismo", nameEN: "Cycling", muscle: .cardio, load: .bodyweight, measure: .time,
              equipment: "Bicicleta", equipmentEN: "Bike"),
        Extra(key: "swimming", name: "Nadar", nameEN: "Swimming", muscle: .cardio, load: .bodyweight, measure: .time,
              equipment: "Alberca", equipmentEN: "Pool"),
    ]

    static func importantGuide(_ key: String) -> Guide? {
        switch key {
        case "standing-db-shoulder-press":
            Guide(detail: "Mancuernas · de pie · empuje vertical", focus: "Hombros y abdomen",
                  steps: ["Párate con los pies al ancho de la cadera y las mancuernas a la altura de los hombros.",
                          "Aprieta glúteos y abdomen para que la espalda baja no se arquee.",
                          "Empuja las mancuernas hacia arriba hasta extender los brazos sobre la cabeza.",
                          "Baja despacio hasta la altura de las orejas."],
                  mistakes: "Echar la cadera al frente y arquear la espalda para subir. Ayudarte con las rodillas (eso ya es un push press). Bajar a medias.")
        case "db-upright-row":
            Guide(detail: "Mancuernas · de pie · jalón vertical", focus: "Hombros, parte lateral",
                  steps: ["Párate con una mancuerna en cada mano frente a los muslos.",
                          "Sube las mancuernas pegadas al cuerpo llevando los codos hacia afuera y arriba.",
                          "Para cuando los codos lleguen a la altura de los hombros.",
                          "Baja despacio."],
                  mistakes: "Subir los codos más arriba de los hombros: molesta el hombro. Encoger los hombros hacia las orejas. Balancear el torso.")
        case "band-pull-apart":
            Guide(detail: "Banda · de pie · brazos extendidos", focus: "Hombro posterior y espalda alta",
                  steps: ["Toma la banda con las dos manos al frente, a la altura del pecho, brazos extendidos.",
                          "Abre los brazos hacia los lados hasta que la banda toque el pecho, juntando las escápulas.",
                          "Regresa despacio sin soltar la tensión."],
                  mistakes: "Doblar los codos para que sea más fácil. Subir los hombros hacia las orejas. Arquear la espalda baja al abrir.")
        case "cable-external-rotation":
            Guide(detail: "Polea a la altura del codo · de lado · un brazo", focus: "Manguito rotador",
                  steps: ["Párate de lado a la polea y toma el estribo con la mano más lejana.",
                          "Pega el codo al costado, doblado a 90°, con el antebrazo cruzando el abdomen.",
                          "Gira el antebrazo hacia afuera sin despegar el codo.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Despegar el codo del cuerpo. Girar el torso en lugar del brazo. Usar tanto peso que el movimiento se vuelve un jalón.")
        case "pendlay-row":
            Guide(detail: "Barra · desde el piso · remo", focus: "Espalda alta y dorsales",
                  steps: ["Con la barra en el piso, inclínate hasta que el torso quede casi paralelo al piso, espalda recta.",
                          "Toma la barra un poco más abierta que los hombros.",
                          "Jálala de golpe hacia la parte baja del pecho sin levantar el torso.",
                          "Bájala hasta el piso y deja que se detenga antes de la siguiente."],
                  mistakes: "Levantar el torso para ayudarte con el impulso. Redondear la espalda. No dejar que la barra se detenga en el piso.")
        case "db-deadlift":
            Guide(detail: "Mancuernas · desde el piso · bisagra", focus: "Espalda, glúteos y piernas",
                  steps: ["Párate con las mancuernas a los lados de los pies.",
                          "Baja doblando cadera y rodillas, con la espalda recta, y tómalas.",
                          "Sube empujando el piso con los pies hasta quedar de pie, con las mancuernas pegadas a las piernas.",
                          "Baja con el mismo camino hasta que toquen el piso."],
                  mistakes: "Redondear la espalda al bajar o al subir. Dejar las mancuernas lejos del cuerpo. Subir primero la cadera y luego el torso.")
        case "bodyweight-squat":
            Guide(detail: "Peso corporal · de pie · sentadilla", focus: "Cuádriceps y glúteos",
                  steps: ["Párate con los pies un poco más abiertos que la cadera y las puntas ligeramente afuera.",
                          "Baja como si te sentaras atrás, con las rodillas siguiendo la punta de los pies.",
                          "Llega al menos hasta que los muslos queden paralelos al piso, con el peso en todo el pie.",
                          "Sube empujando el piso hasta quedar de pie."],
                  mistakes: "Levantar los talones. Dejar que las rodillas se vayan hacia adentro. Bajar a medias.")
        case "db-squat":
            Guide(detail: "Mancuernas a los lados · de pie · sentadilla", focus: "Cuádriceps y glúteos",
                  steps: ["Párate con una mancuerna en cada mano a los lados, pies al ancho de los hombros.",
                          "Baja con el pecho arriba y las rodillas siguiendo la punta de los pies.",
                          "Llega hasta que los muslos queden paralelos al piso, sin que las mancuernas toquen el piso.",
                          "Sube empujando con todo el pie."],
                  mistakes: "Inclinarte al frente por el peso de las mancuernas. Levantar los talones. Dejar que las rodillas se vayan hacia adentro.")
        case "captains-chair-knee-raise":
            Guide(detail: "Silla romana · apoyado en antebrazos · elevación de rodillas", focus: "Abdomen",
                  steps: ["Apoya los antebrazos en los cojines y la espalda en el respaldo, con las piernas colgando.",
                          "Sube las rodillas hacia el pecho enrollando un poco la cadera.",
                          "Baja despacio sin balancearte."],
                  mistakes: "Balancear las piernas para subir. Despegar la espalda del respaldo. Subir las rodillas solo hasta la cadera, sin enrollar.")
        case "alternating-db-curl":
            Guide(detail: "Mancuernas · de pie · un brazo y luego el otro", focus: "Bíceps",
                  steps: ["Párate con una mancuerna en cada mano, brazos extendidos y palmas al frente.",
                          "Sube una mancuerna doblando el codo, sin moverlo de su lugar.",
                          "Bájala despacio y sube la otra. Cada lado cuenta como una rep."],
                  mistakes: "Balancear el torso para subir. Mover el codo al frente. Bajar rápido y sin control.")
        case "air-bike":
            Guide(detail: "Máquina · bicicleta de aire · por tiempo", focus: "Cardio, piernas y brazos",
                  steps: ["Ajusta el asiento: con el pedal abajo, la rodilla queda un poco doblada.",
                          "Pedalea y empuja y jala las manijas al mismo tiempo.",
                          "Entre más fuerte vas, más resiste el ventilador: sigue el ritmo que pida tu sesión."],
                  mistakes: "Empezar a tope y quedarte sin aire al minuto. Encorvar la espalda. Usar solo las piernas.")
        case "running":
            Guide(detail: "Afuera o en pista · por tiempo", focus: "Cardio",
                  steps: ["Empieza caminando o trotando suave cinco minutos.",
                          "Corre erguido, con pasos cortos y los brazos sueltos.",
                          "Lleva un ritmo en el que todavía puedas decir frases cortas, salvo que tu sesión pida intervalos."],
                  mistakes: "Salir muy rápido. Dar zancadas largas que caen con el talón muy adelante. Correr tenso, con los hombros arriba.")
        case "walking":
            Guide(detail: "Afuera o en pista · por tiempo", focus: "Cardio",
                  steps: ["Camina erguido, con la vista al frente.",
                          "Mueve los brazos al ritmo de los pasos.",
                          "Sube el paso hasta que respires más fuerte sin quedarte sin aire."],
                  mistakes: "Ir viendo el teléfono. Encorvarte. Dar pasos tan largos que el talón golpea.")
        case "cycling":
            Guide(detail: "Bicicleta · afuera · por tiempo", focus: "Cardio y piernas",
                  steps: ["Ajusta el asiento: con el pedal abajo, la rodilla queda un poco doblada.",
                          "Empieza suave unos minutos para calentar.",
                          "Lleva una cadencia ágil, cambiando de velocidad antes de que te cueste pedalear."],
                  mistakes: "Asiento muy bajo: cansa las rodillas. Ir en una velocidad muy dura. Rodar sin casco.")
        case "swimming":
            Guide(detail: "Alberca · por tiempo", focus: "Cardio y todo el cuerpo",
                  steps: ["Calienta con unos largos suaves.",
                          "Nada al estilo que domines, con respiraciones regulares.",
                          "Descansa en la orilla cuando lo pida tu sesión."],
                  mistakes: "Aguantar la respiración. Levantar mucho la cabeza para respirar. Empezar muy rápido.")
        default: nil
        }
    }
}
