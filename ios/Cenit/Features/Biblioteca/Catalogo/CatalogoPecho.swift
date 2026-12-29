import Foundation
import CenitDesign

// La biblioteca ampliada: pecho (42 ejercicios; 8 variantes de agarre y postura). Ver `LibraryCatalog.more`.
extension LibraryCatalog {
    static let chest: [Extra] = [
        Extra(key: "decline-db-press", name: "Press declinado con mancuernas", nameEN: "Decline dumbbell press", muscle: .chest,
              load: .dumbbells, secondary: [.triceps, .shoulders]),
        Extra(key: "smith-bench-press", name: "Press banca en Smith", nameEN: "Smith machine bench press", muscle: .chest,
              load: .machine, secondary: [.triceps, .shoulders], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "floor-press", name: "Press en el piso", nameEN: "Floor press", muscle: .chest, load: .barbell,
              secondary: [.triceps, .shoulders]),
        Extra(key: "cable-chest-press", name: "Press de pecho en polea", nameEN: "Cable chest press", muscle: .chest,
              load: .cable, secondary: [.triceps, .shoulders]),
        Extra(key: "pec-deck", name: "Pec deck", nameEN: "Pec deck", muscle: .chest, load: .machine, secondary: [.shoulders]),
        Extra(key: "high-cable-crossover", name: "Cruce de poleas alto", nameEN: "High cable crossover", muscle: .chest,
              load: .cable, secondary: [.shoulders]),
        Extra(key: "incline-cable-fly", name: "Aperturas inclinadas en polea", nameEN: "Incline cable fly", muscle: .chest,
              load: .cable, secondary: [.shoulders]),
        Extra(key: "db-pullover", name: "Pullover con mancuerna", nameEN: "Dumbbell pullover", muscle: .chest, load: .dumbbells,
              secondary: [.back, .triceps]),
        Extra(key: "chest-dip", name: "Fondos para pecho", nameEN: "Chest dips", muscle: .chest, load: .bodyweight,
              secondary: [.triceps, .shoulders]),
        Extra(key: "incline-push-up", name: "Lagartijas inclinadas", nameEN: "Incline push-ups", muscle: .chest,
              load: .bodyweight, secondary: [.triceps, .shoulders], measure: .reps),
        Extra(key: "knee-push-up", name: "Lagartijas con rodillas", nameEN: "Knee push-ups", muscle: .chest, load: .bodyweight,
              secondary: [.triceps, .shoulders], measure: .reps),
        Extra(key: "wide-push-up", name: "Lagartijas abiertas", nameEN: "Wide push-ups", muscle: .chest, load: .bodyweight,
              secondary: [.shoulders, .triceps], measure: .reps),
        Extra(key: "wide-grip-bench-press", name: "Press banca con agarre abierto", nameEN: "Wide-grip bench press",
              muscle: .chest, load: .barbell, secondary: [.shoulders, .triceps]),
        Extra(key: "smith-decline-press", name: "Press declinado en Smith", nameEN: "Smith machine decline press",
              muscle: .chest, load: .machine, secondary: [.triceps, .shoulders], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "decline-machine-press", name: "Press declinado en máquina", nameEN: "Decline machine chest press",
              muscle: .chest, load: .machine, secondary: [.triceps, .shoulders]),
        Extra(key: "incline-cable-press", name: "Press inclinado en polea", nameEN: "Incline cable press",
              muscle: .chest, load: .cable, secondary: [.shoulders, .triceps]),
        Extra(key: "decline-db-fly", name: "Aperturas declinadas", nameEN: "Decline dumbbell fly",
              muscle: .chest, load: .dumbbells, secondary: [.shoulders]),
        Extra(key: "single-arm-cable-fly", name: "Apertura en polea a un brazo", nameEN: "Single-arm cable fly",
              muscle: .chest, load: .cable, secondary: [.shoulders], unilateral: true),
        Extra(key: "flat-cable-fly", name: "Aperturas en polea en banco plano", nameEN: "Flat bench cable fly",
              muscle: .chest, load: .cable, secondary: [.shoulders]),
        Extra(key: "neutral-grip-db-press", name: "Press con mancuernas con agarre neutro", nameEN: "Neutral-grip dumbbell press",
              muscle: .chest, load: .dumbbells, secondary: [.triceps, .shoulders]),
        Extra(key: "incline-neutral-db-press", name: "Press inclinado con agarre neutro", nameEN: "Incline neutral-grip dumbbell press",
              muscle: .chest, load: .dumbbells, secondary: [.shoulders, .triceps]),
        Extra(key: "single-arm-db-press", name: "Press con mancuerna a un brazo", nameEN: "Single-arm dumbbell press",
              muscle: .chest, load: .dumbbells, secondary: [.triceps, .shoulders, .core], unilateral: true),
        Extra(key: "db-floor-press", name: "Press en el piso con mancuernas", nameEN: "Dumbbell floor press",
              muscle: .chest, load: .dumbbells, secondary: [.triceps, .shoulders]),
        Extra(key: "plate-press", name: "Press Svend", nameEN: "Svend press",
              muscle: .chest, load: .dumbbells, secondary: [.shoulders], equipment: "Disco", equipmentEN: "Plate"),
        Extra(key: "squeeze-press", name: "Press de mancuernas juntas", nameEN: "Dumbbell squeeze press",
              muscle: .chest, load: .dumbbells, secondary: [.triceps, .shoulders]),
        Extra(key: "archer-push-up", name: "Lagartijas arquero", nameEN: "Archer push-ups",
              muscle: .chest, load: .bodyweight, secondary: [.triceps, .shoulders], measure: .reps),
        Extra(key: "reverse-grip-bench-press", name: "Press banca con agarre supino", nameEN: "Reverse-grip bench press",
              muscle: .chest, load: .barbell, secondary: [.triceps, .shoulders]),
        Extra(key: "trx-push-up", name: "Lagartijas en TRX", nameEN: "TRX push-ups",
              muscle: .chest, load: .bodyweight, secondary: [.triceps, .shoulders, .core], measure: .reps, equipment: "TRX", equipmentEN: "TRX"),
        // Tanda 10: pecho en cada equipo del gimnasio
        Extra(key: "iso-lateral-chest-press", name: "Press de pecho en Hammer", nameEN: "Iso-lateral chest press",
              muscle: .chest, load: .machine, secondary: [.triceps, .shoulders], equipment: "Máquina de discos",
              equipmentEN: "Plate-loaded machine"),
        Extra(key: "weighted-push-up", name: "Lagartijas con lastre", nameEN: "Weighted push-ups",
              muscle: .chest, load: .bodyweight, secondary: [.triceps, .shoulders], equipment: "Disco o chaleco",
              equipmentEN: "Plate or vest"),
        Extra(key: "clap-push-up", name: "Lagartijas con aplauso", nameEN: "Clap push-ups",
              muscle: .chest, load: .bodyweight, secondary: [.triceps, .shoulders], measure: .reps),
        Extra(key: "band-chest-press", name: "Press de pecho con banda", nameEN: "Band chest press",
              muscle: .chest, load: .bodyweight, secondary: [.triceps, .shoulders], measure: .reps, equipment: "Banda",
              equipmentEN: "Band"),
        Extra(key: "band-chest-fly", name: "Aperturas de pecho con banda", nameEN: "Band chest fly",
              muscle: .chest, load: .bodyweight, secondary: [.shoulders], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "kb-floor-press", name: "Press en el piso con pesas rusas", nameEN: "Kettlebell floor press",
              muscle: .chest, load: .dumbbells, secondary: [.triceps, .shoulders], equipment: "Pesa rusa",
              equipmentEN: "Kettlebell"),
        // Variantes de agarre y postura.
        Extra(key: "pause-bench-press", name: "Press banca con pausa", nameEN: "Paused bench press",
              muscle: .chest, load: .barbell, secondary: [.triceps, .shoulders]),
        Extra(key: "feet-up-bench-press", name: "Press banca con pies arriba", nameEN: "Feet-up bench press",
              muscle: .chest, load: .barbell, secondary: [.triceps, .shoulders]),
        Extra(key: "low-incline-db-press", name: "Press inclinado bajo con mancuernas", nameEN: "Low-incline dumbbell press",
              muscle: .chest, load: .dumbbells, secondary: [.shoulders, .triceps]),
        Extra(key: "single-arm-incline-db-press", name: "Press inclinado a un brazo con mancuerna", nameEN: "Single-arm incline dumbbell press",
              muscle: .chest, load: .dumbbells, secondary: [.shoulders, .triceps, .core], unilateral: true),
        Extra(key: "alternating-db-bench-press", name: "Press banca alterno con mancuernas", nameEN: "Alternating dumbbell bench press",
              muscle: .chest, load: .dumbbells, secondary: [.triceps, .shoulders, .core]),
        Extra(key: "single-arm-machine-chest-press", name: "Press en máquina a un brazo", nameEN: "Single-arm machine chest press",
              muscle: .chest, load: .machine, secondary: [.triceps, .shoulders], unilateral: true),
        Extra(key: "single-arm-cable-chest-press", name: "Press de pecho en polea a un brazo", nameEN: "Single-arm cable chest press",
              muscle: .chest, load: .cable, secondary: [.triceps, .shoulders, .core], unilateral: true),
        Extra(key: "close-grip-incline-press", name: "Press inclinado cerrado con barra", nameEN: "Close-grip incline bench press",
              muscle: .chest, load: .barbell, secondary: [.triceps, .shoulders]),
    ]

    static func chestGuide(_ key: String) -> Guide? {
        switch key {
        case "decline-db-press":
            Guide(detail: "Mancuernas · banco declinado · empuje", focus: "Pecho, parte baja",
                  steps: ["Acuéstate en el banco declinado con las piernas bien sujetas y una mancuerna en cada mano.",
                          "Baja las mancuernas a los lados de la parte baja del pecho con los codos a 45°.",
                          "Empuja hacia arriba hasta extender los brazos, sin chocarlas."],
                  mistakes: "Abrir los codos a 90°. Bajar a medias. Soltar las mancuernas de golpe al terminar.")
        case "smith-bench-press":
            Guide(detail: "Máquina Smith · banco plano · empuje horizontal", focus: "Pecho",
                  steps: ["Pon el banco bajo la barra de modo que baje a la parte baja del pecho.",
                          "Escápulas juntas y pies firmes; gira la barra para soltarla.",
                          "Baja la barra al pecho con los codos a 45° y empuja hasta extender los brazos."],
                  mistakes: "Poner el banco donde la barra cae en el cuello. Rebotar la barra en el pecho. Despegar la cadera del banco.")
        case "floor-press":
            Guide(detail: "Barra · acostado en el piso · empuje horizontal", focus: "Pecho y tríceps",
                  steps: ["Acuéstate en el piso dentro del rack, con la barra sobre los ojos y las rodillas dobladas.",
                          "Baja la barra hasta que la parte de atrás de los brazos toque el piso, con los codos a 45°.",
                          "Haz una pausa corta y empuja hasta extender los brazos."],
                  mistakes: "Rebotar los codos en el piso. Abrir los codos a 90°. Hacerlo sin seguros en el rack.")
        case "cable-chest-press":
            Guide(detail: "Polea doble · de pie · empuje horizontal", focus: "Pecho",
                  steps: ["Poleas a la altura del pecho. Toma una manija en cada mano y da un paso al frente, un pie adelante.",
                          "Con las manos junto al pecho, empuja al frente hasta casi extender los brazos.",
                          "Regresa despacio hasta que las manos lleguen otra vez al pecho."],
                  mistakes: "Inclinarte de más hacia adelante. Subir los hombros al empujar. Dejar que las poleas te jalen de regreso.")
        case "pec-deck":
            Guide(detail: "Máquina · sentado · apertura", focus: "Pecho",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura del pecho.",
                          "Espalda pegada al respaldo y codos un poco doblados.",
                          "Junta las manijas frente al pecho en un arco y regresa despacio hasta sentir el estiramiento."],
                  mistakes: "Abrir de más y forzar los hombros. Despegar la espalda del respaldo. Dejar que el peso regrese de golpe.")
        case "high-cable-crossover":
            Guide(detail: "Polea doble · desde arriba · apertura", focus: "Pecho, parte baja",
                  steps: ["Poleas arriba. Toma una manija en cada mano y da un paso al frente, con el torso un poco inclinado.",
                          "Con los codos un poco doblados, baja las manos en un arco hasta juntarlas frente a la cadera.",
                          "Regresa despacio hasta sentir el estiramiento en el pecho."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Usar tanto peso que el cuerpo se mueve. Subir los hombros.")
        case "incline-cable-fly":
            Guide(detail: "Polea doble · banco inclinado · apertura", focus: "Pecho, parte alta",
                  steps: ["Banco a 30° entre dos poleas bajas. Acuéstate con una manija en cada mano.",
                          "Con los codos un poco doblados, junta las manos arriba del pecho en un arco.",
                          "Abre despacio hasta sentir el estiramiento, sin bajar las manos de la línea de los hombros."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Abrir de más y forzar los hombros. Inclinar el banco más de 45°.")
        case "db-pullover":
            Guide(detail: "Mancuerna · acostado en un banco · brazos sobre la cabeza", focus: "Pecho y dorsales",
                  steps: ["Acuéstate en el banco y sostén una mancuerna con las dos manos arriba del pecho.",
                          "Con los codos un poco doblados, baja la mancuerna por detrás de la cabeza en un arco.",
                          "Baja hasta sentir el estiramiento y regresa por el mismo arco hasta arriba del pecho."],
                  mistakes: "Doblar y estirar los codos en cada rep. Bajar más de lo que tus hombros aguantan. Arquear mucho la espalda baja.")
        case "chest-dip":
            Guide(detail: "Paralelas · torso al frente · empuje", focus: "Pecho, parte baja",
                  steps: ["Sube a las paralelas con los brazos extendidos y los hombros abajo.",
                          "Inclina el torso al frente y cruza los pies detrás.",
                          "Baja doblando los codos, un poco abiertos, hasta sentir el estiramiento en el pecho.",
                          "Empuja hasta extender los brazos otra vez."],
                  mistakes: "Bajar más de lo que tus hombros aguantan cómodos. Quedarte con el torso vertical y volverlo tríceps. Subir los hombros hacia las orejas.")
        case "incline-push-up":
            Guide(detail: "Peso corporal · manos en un banco · empuje", focus: "Pecho, parte baja",
                  steps: ["Apoya las manos en un banco o una barra, un poco más abiertas que los hombros.",
                          "Con el cuerpo en línea recta, baja el pecho hacia el banco con los codos a 45°.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Dejar caer la cadera. Abrir los codos a 90°. Bajar a medias.")
        case "knee-push-up":
            Guide(detail: "Peso corporal · rodillas en el piso · empuje", focus: "Pecho y tríceps",
                  steps: ["Apoya las manos un poco más abiertas que los hombros y las rodillas en el piso.",
                          "Con el cuerpo en línea de las rodillas a la cabeza, baja el pecho hacia el piso.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Doblar la cadera y sacar los glúteos. Abrir los codos a 90°. Bajar a medias.")
        case "wide-push-up":
            Guide(detail: "Peso corporal · manos abiertas · empuje", focus: "Pecho",
                  steps: ["Manos en el piso bastante más abiertas que los hombros, cuerpo en línea recta.",
                          "Baja el pecho hacia el piso hasta que quede a unos centímetros.",
                          "Empuja hasta extender los brazos sin perder la línea."],
                  mistakes: "Abrir tanto las manos que duelen los hombros. Dejar caer la cadera. Bajar a medias.")
        case "wide-grip-bench-press":
            Guide(detail: "Barra · banco plano · agarre abierto", focus: "Pecho",
                  steps: ["Acuéstate en el banco y toma la barra bastante más abierta que los hombros.",
                          "Junta las escápulas, pies firmes, y saca la barra del rack.",
                          "Baja la barra a la mitad del pecho y empuja hasta extender los brazos."],
                  mistakes: "Abrir tanto las manos que duelen los hombros. Rebotar la barra en el pecho. Despegar la cadera del banco.")
        case "smith-decline-press":
            Guide(detail: "Máquina Smith · banco declinado · empuje", focus: "Pecho, parte baja",
                  steps: ["Pon el banco declinado bajo la barra, de modo que baje a la parte baja del pecho.",
                          "Sujeta bien las piernas, toma la barra un poco más abierta que los hombros y gírala para soltarla.",
                          "Baja la barra a la parte baja del pecho y empuja hasta extender los brazos."],
                  mistakes: "Poner el banco donde la barra cae en el cuello. Abrir los codos a 90°. Bajar a medias.")
        case "decline-machine-press":
            Guide(detail: "Máquina · sentado · empuje hacia abajo", focus: "Pecho, parte baja",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura de la parte baja del pecho.",
                          "Espalda pegada al respaldo y pies firmes en el piso.",
                          "Empuja las manijas al frente y hacia abajo hasta casi extender los brazos, y regresa despacio."],
                  mistakes: "Despegar la espalda del respaldo. Dejar que el peso regrese de golpe. Subir los hombros al empujar.")
        case "incline-cable-press":
            Guide(detail: "Polea doble · banco inclinado · empuje", focus: "Pecho, parte alta",
                  steps: ["Banco a 30° entre dos poleas bajas. Acuéstate con una manija en cada mano junto al pecho.",
                          "Empuja las manijas hacia arriba hasta casi extender los brazos, sin chocarlas.",
                          "Baja despacio hasta que las manos lleguen otra vez a los lados del pecho."],
                  mistakes: "Inclinar el banco más de 45°. Abrir los codos a 90°. Dejar que las poleas te jalen de regreso.")
        case "decline-db-fly":
            Guide(detail: "Mancuernas · banco declinado · apertura", focus: "Pecho, parte baja",
                  steps: ["Acuéstate en el banco declinado con las piernas sujetas y las mancuernas arriba del pecho, palmas hacia adentro.",
                          "Con los codos un poco doblados, abre los brazos en arco hasta sentir el estiramiento.",
                          "Cierra por el mismo arco hasta juntar las mancuernas arriba del pecho."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Abrir de más y forzar los hombros. Usar demasiado peso.")
        case "single-arm-cable-fly":
            Guide(detail: "Polea · de pie · un brazo · apertura", focus: "Pecho",
                  steps: ["Polea a la altura del pecho. Párate de lado a ella y toma el estribo con la mano más cercana.",
                          "Con el codo un poco doblado, lleva la mano en arco hasta el centro del pecho.",
                          "Regresa despacio hasta sentir el estiramiento. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para mover el peso. Doblar mucho el codo. Dejar que la polea te jale el brazo hacia atrás.")
        case "flat-cable-fly":
            Guide(detail: "Polea doble · banco plano · apertura", focus: "Pecho",
                  steps: ["Pon un banco plano entre dos poleas bajas y acuéstate con una manija en cada mano.",
                          "Con los codos un poco doblados, junta las manos arriba del pecho en un arco.",
                          "Abre despacio hasta que las manos queden a la altura del pecho y sientas el estiramiento."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Bajar las manos más abajo del banco. Despegar los hombros del banco.")
        case "neutral-grip-db-press":
            Guide(detail: "Mancuernas · banco plano · palmas hacia adentro", focus: "Pecho y tríceps",
                  steps: ["Acuéstate en el banco con una mancuerna en cada mano y las palmas mirándose.",
                          "Baja las mancuernas a los lados del pecho con los codos cerca del cuerpo.",
                          "Empuja hacia arriba hasta extender los brazos, sin girar las palmas."],
                  mistakes: "Abrir los codos a los lados. Bajar a medias. Chocar las mancuernas arriba.")
        case "incline-neutral-db-press":
            Guide(detail: "Mancuernas · banco inclinado · palmas hacia adentro", focus: "Pecho, parte alta",
                  steps: ["Banco a 30°. Acuéstate con una mancuerna en cada mano y las palmas mirándose.",
                          "Baja las mancuernas a los lados de la parte alta del pecho, codos cerca del cuerpo.",
                          "Empuja hacia arriba hasta extender los brazos."],
                  mistakes: "Inclinar el banco más de 45°. Abrir los codos a los lados. Arquear la espalda baja para empujar.")
        case "single-arm-db-press":
            Guide(detail: "Mancuerna · banco plano · un brazo", focus: "Pecho y abdomen",
                  steps: ["Acuéstate en el banco con una mancuerna en una mano; la otra mano en el pecho o el banco.",
                          "Baja la mancuerna al lado del pecho con el codo a 45°, sin dejar que el cuerpo gire.",
                          "Empuja hasta extender el brazo. Termina las reps y cambia de lado."],
                  mistakes: "Dejar que la cadera y el hombro se despeguen del lado libre. Abrir el codo a 90°. Bajar a medias.")
        case "db-floor-press":
            Guide(detail: "Mancuernas · acostado en el piso · empuje", focus: "Pecho y tríceps",
                  steps: ["Acuéstate en el piso con las rodillas dobladas y una mancuerna en cada mano arriba del pecho.",
                          "Baja hasta que la parte de atrás de los brazos toque el piso, con los codos a 45°.",
                          "Haz una pausa corta y empuja hasta extender los brazos."],
                  mistakes: "Rebotar los codos en el piso. Abrir los codos a 90°. Soltar las mancuernas de golpe al terminar.")
        case "plate-press":
            Guide(detail: "Disco · de pie · apretar y empujar", focus: "Pecho, parte interna",
                  steps: ["De pie, aprieta un disco entre las palmas frente al pecho.",
                          "Sin dejar de apretar, empuja el disco al frente hasta extender los brazos.",
                          "Regresa despacio al pecho, apretando todo el tiempo."],
                  mistakes: "Dejar de apretar el disco. Subir los hombros. Usar un disco tan pesado que solo lo sostienes.")
        case "squeeze-press":
            Guide(detail: "Mancuernas · banco plano · juntas", focus: "Pecho, parte interna",
                  steps: ["Acuéstate con una mancuerna en cada mano, palmas mirándose y las mancuernas pegadas arriba del pecho.",
                          "Apriétalas una contra otra y bájalas juntas hasta el pecho.",
                          "Empuja hasta extender los brazos sin dejar de apretarlas."],
                  mistakes: "Separar las mancuernas al bajar. Dejar de apretar. Rebotarlas en el pecho.")
        case "archer-push-up":
            Guide(detail: "Peso corporal · manos muy abiertas · un lado a la vez", focus: "Pecho y tríceps",
                  steps: ["Desde lagartija, abre las manos mucho más que los hombros.",
                          "Baja el pecho hacia una mano doblando ese brazo; el otro se queda estirado.",
                          "Empuja hasta arriba y repite hacia el otro lado."],
                  mistakes: "Dejar caer la cadera. Doblar el brazo que debe quedar estirado. Bajar a medias.")
        case "reverse-grip-bench-press":
            Guide(detail: "Barra · banco plano · palmas hacia ti", focus: "Pecho, parte alta",
                  steps: ["Acuéstate en el banco y toma la barra con las palmas hacia ti, al ancho de los hombros.",
                          "Con alguien que te ayude, saca la barra y bájala a la parte baja del pecho con los codos pegados.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Hacerlo sin ayudante: la barra se resbala más fácil. Abrir los codos. Doblar las muñecas hacia atrás.")
        case "trx-push-up":
            Guide(detail: "TRX · cuerpo inclinado · empuje", focus: "Pecho y abdomen",
                  steps: ["Toma las manijas del TRX, de espaldas al anclaje, e inclínate al frente con los brazos estirados.",
                          "Con el cuerpo en línea recta, baja el pecho entre las manijas doblando los codos.",
                          "Empuja hasta extender los brazos sin que las manijas se abran."],
                  mistakes: "Dejar caer la cadera. Dejar que las manijas se abran hacia los lados. Bajar a medias.")
        case "iso-lateral-chest-press":
            Guide(detail: "Máquina de discos · sentado · cada brazo por su lado", focus: "Pecho",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura de la parte media del pecho.",
                          "Espalda pegada al respaldo y escápulas juntas; toma una manija en cada mano.",
                          "Empuja al frente hasta casi extender los brazos y regresa despacio hasta sentir el estiramiento."],
                  mistakes: "Sentarte tan bajo que empujas hacia arriba. Despegar la espalda del respaldo. Dejar que los discos choquen al regresar.")
        case "weighted-push-up":
            Guide(detail: "Peso corporal · disco en la espalda · empuje", focus: "Pecho y tríceps",
                  steps: ["Ponte en posición de lagartija y pide que te coloquen un disco sobre la parte alta de la espalda, o usa un chaleco con peso.",
                          "Con el cuerpo en línea recta, baja el pecho hasta unos centímetros del piso con los codos a 45°.",
                          "Empuja hasta extender los brazos sin que el disco se mueva."],
                  mistakes: "Poner el disco en la espalda baja. Dejar caer la cadera. Bajar a medias para aguantar el peso.")
        case "clap-push-up":
            Guide(detail: "Peso corporal · explosivo · empuje", focus: "Pecho y potencia",
                  steps: ["Desde lagartija, baja el pecho hacia el piso con el cuerpo en línea recta.",
                          "Empuja tan fuerte que las manos se despeguen del piso y da un aplauso rápido.",
                          "Cae con los codos un poco doblados y baja directo a la siguiente rep."],
                  mistakes: "Caer con los brazos rígidos. Dejar caer la cadera. Seguir cuando ya no despegas con fuerza.")
        case "band-chest-press":
            Guide(detail: "Banda · de pie · empuje horizontal", focus: "Pecho",
                  steps: ["Pasa la banda por detrás de la espalda, a la altura de las axilas, y toma una punta en cada mano.",
                          "Con un pie adelante y las manos junto al pecho, empuja al frente hasta casi extender los brazos.",
                          "Regresa despacio hasta que las manos lleguen otra vez al pecho."],
                  mistakes: "Dejar que la banda se baje a la cintura. Subir los hombros al empujar. Soltar la tensión de golpe al regresar.")
        case "band-chest-fly":
            Guide(detail: "Banda · de pie · apertura", focus: "Pecho",
                  steps: ["Pasa la banda por detrás de la espalda, a la altura de las axilas, y toma una punta en cada mano con los brazos abiertos.",
                          "Con los codos un poco doblados, junta las manos frente al pecho en un arco.",
                          "Abre despacio hasta que los brazos queden en línea con los hombros."],
                  mistakes: "Doblar mucho los codos y convertirlo en un press. Abrir los brazos más atrás de los hombros. Subir los hombros.")
        case "kb-floor-press":
            Guide(detail: "Pesas rusas · acostado en el piso · empuje", focus: "Pecho y tríceps",
                  steps: ["Acuéstate en el piso con las rodillas dobladas y una pesa rusa en cada mano, la bola apoyada en el dorso del antebrazo.",
                          "Baja hasta que la parte de atrás de los brazos toque el piso, con los codos a 45°.",
                          "Haz una pausa corta y empuja hasta extender los brazos con las muñecas rectas."],
                  mistakes: "Doblar las muñecas hacia atrás. Rebotar los codos en el piso. Abrir los codos a 90°.")
        case "pause-bench-press":
            Guide(detail: "Barra · pausa en el pecho · banco plano", focus: "Pecho, tríceps",
                  steps: ["Acuéstate con los ojos bajo la barra, los pies firmes y los omóplatos juntos.",
                          "Baja la barra controlada hasta tocar la parte baja del pecho.",
                          "Déjala quieta en el pecho uno o dos segundos sin perder la tensión.",
                          "Empuja fuerte hacia arriba hasta estirar los brazos."],
                  mistakes: "Rebotar la barra en el pecho. Relajar la espalda durante la pausa. Despegar la cadera del banco al empujar.")
        case "feet-up-bench-press":
            Guide(detail: "Barra · piernas arriba · banco plano", focus: "Pecho, tríceps",
                  steps: ["Acuéstate en el banco y sube las piernas con las rodillas dobladas sobre la cadera.",
                          "Toma la barra un poco más abierta que los hombros y sácala del rack.",
                          "Baja hasta tocar el pecho con la espalda baja pegada al banco.",
                          "Empuja hacia arriba sin mover las piernas."],
                  mistakes: "Usar el mismo peso que en el press banca normal. Arquear la espalda baja. Mecer las piernas para ayudarte.")
        case "low-incline-db-press":
            Guide(detail: "Mancuernas · banco a 15–30° · pecho alto", focus: "Pecho alto, hombros",
                  steps: ["Pon el banco en la primera o segunda muesca, entre 15 y 30 grados.",
                          "Siéntate con las mancuernas en los muslos y recuéstate llevándolas al pecho.",
                          "Empuja hacia arriba hasta que casi se toquen sobre el pecho.",
                          "Baja despacio hasta los lados del pecho, con los codos un poco por debajo de los hombros."],
                  mistakes: "Subir tanto el banco que se vuelve press de hombro. Abrir los codos a 90 grados. Chocar las mancuernas arriba.")
        case "single-arm-incline-db-press":
            Guide(detail: "Mancuerna · banco inclinado · un brazo", focus: "Pecho alto, abdomen",
                  steps: ["Recuéstate en el banco inclinado con una mancuerna junto al pecho y la otra mano en el abdomen.",
                          "Aprieta el abdomen para que el cuerpo no gire.",
                          "Empuja la mancuerna hacia arriba y un poco hacia el centro.",
                          "Baja despacio y termina las repeticiones antes de cambiar de lado."],
                  mistakes: "Dejar que el hombro contrario se despegue del banco. Girar el tronco hacia la mancuerna. Bajar sin control.")
        case "alternating-db-bench-press":
            Guide(detail: "Mancuernas · banco plano · un lado y otro", focus: "Pecho, tríceps",
                  steps: ["Acuéstate en el banco plano con las dos mancuernas arriba y los brazos estirados.",
                          "Baja una mancuerna al lado del pecho mientras la otra se queda arriba.",
                          "Súbela y luego baja la del otro lado.",
                          "Cuenta una repetición por cada lado."],
                  mistakes: "Doblar el brazo que espera arriba. Girar el cuerpo hacia el lado que baja. Ir tan rápido que pierdes el control.")
        case "single-arm-machine-chest-press":
            Guide(detail: "Máquina · sentado · un brazo", focus: "Pecho, tríceps",
                  steps: ["Ajusta el asiento para que los mangos queden a la altura del pecho.",
                          "Toma un mango y apoya la otra mano en el asiento o en tu pierna.",
                          "Empuja hasta casi estirar el brazo, sin despegar la espalda del respaldo.",
                          "Regresa despacio y cambia de lado al terminar."],
                  mistakes: "Girar el tronco para empujar más. Despegar el hombro del respaldo. Dejar que la palanca regrese de golpe.")
        case "single-arm-cable-chest-press":
            Guide(detail: "Polea · de pie · un brazo", focus: "Pecho, abdomen",
                  steps: ["Pon la polea a la altura del pecho y toma el estribo con una mano, de espaldas a la torre.",
                          "Da un paso al frente con el pie contrario y aprieta el abdomen.",
                          "Empuja el estribo al frente hasta estirar el brazo.",
                          "Regresa despacio hasta que la mano quede junto al pecho."],
                  mistakes: "Girar el tronco con el empuje. Dejar que el cable jale el hombro hacia atrás. Arquear la espalda baja.")
        case "close-grip-incline-press":
            Guide(detail: "Barra · banco inclinado · manos al ancho de los hombros", focus: "Pecho alto, tríceps",
                  steps: ["En el banco inclinado, toma la barra con las manos al ancho de los hombros.",
                          "Sácala del rack y baja con los codos cerca del cuerpo.",
                          "Toca la parte alta del pecho.",
                          "Empuja hasta estirar los brazos."],
                  mistakes: "Juntar tanto las manos que se cargan las muñecas. Abrir los codos. Rebotar la barra en el pecho.")
        default:
            nil
        }
    }
}
