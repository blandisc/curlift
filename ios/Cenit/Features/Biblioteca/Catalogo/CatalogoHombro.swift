import Foundation
import CenitDesign

// La biblioteca ampliada: hombro (65 ejercicios; 8 variantes de agarre y postura). Ver `LibraryCatalog.more`.
extension LibraryCatalog {
    static let shoulders: [Extra] = [
        Extra(key: "machine-shoulder-press", name: "Press de hombro en máquina", nameEN: "Machine shoulder press",
              muscle: .shoulders, load: .machine, secondary: [.triceps]),
        Extra(key: "smith-shoulder-press", name: "Press de hombro en Smith", nameEN: "Smith machine shoulder press",
              muscle: .shoulders, load: .machine, secondary: [.triceps], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "seated-overhead-press", name: "Press militar sentado", nameEN: "Seated overhead press", muscle: .shoulders,
              load: .barbell, secondary: [.triceps]),
        Extra(key: "arnold-press", name: "Press Arnold", nameEN: "Arnold press", muscle: .shoulders, load: .dumbbells,
              secondary: [.triceps]),
        Extra(key: "cable-lateral-raise", name: "Elevaciones laterales en polea", nameEN: "Cable lateral raise",
              muscle: .shoulders, load: .cable, unilateral: true),
        Extra(key: "machine-lateral-raise", name: "Elevaciones laterales en máquina", nameEN: "Machine lateral raise",
              muscle: .shoulders, load: .machine),
        Extra(key: "front-raise", name: "Elevaciones frontales", nameEN: "Front raise", muscle: .shoulders, load: .dumbbells),
        Extra(key: "barbell-front-raise", name: "Elevaciones frontales con barra", nameEN: "Barbell front raise",
              muscle: .shoulders, load: .barbell),
        Extra(key: "cable-front-raise", name: "Elevaciones frontales en polea", nameEN: "Cable front raise", muscle: .shoulders,
              load: .cable),
        Extra(key: "reverse-pec-deck", name: "Pájaros en máquina", nameEN: "Reverse pec deck", muscle: .shoulders,
              load: .machine, secondary: [.back]),
        Extra(key: "cable-rear-delt-fly", name: "Pájaros en polea", nameEN: "Cable rear delt fly", muscle: .shoulders,
              load: .cable, secondary: [.back]),
        Extra(key: "upright-row", name: "Remo al mentón", nameEN: "Upright row", muscle: .shoulders, load: .barbell,
              secondary: [.back]),
        Extra(key: "landmine-press", name: "Press landmine", nameEN: "Landmine press", muscle: .shoulders, load: .barbell,
              secondary: [.chest, .triceps], unilateral: true, equipment: "Barra en landmine", equipmentEN: "Landmine"),
        Extra(key: "push-press", name: "Push press", nameEN: "Push press", muscle: .shoulders, load: .barbell,
              secondary: [.triceps, .legs]),
        Extra(key: "y-raise", name: "Elevación en Y", nameEN: "Y raise", muscle: .shoulders, load: .dumbbells,
              secondary: [.back]),
        Extra(key: "pike-push-up", name: "Lagartijas en pica", nameEN: "Pike push-ups", muscle: .shoulders, load: .bodyweight,
              secondary: [.triceps], measure: .reps),
        Extra(key: "single-arm-db-shoulder-press", name: "Press de hombro a un brazo", nameEN: "Single-arm dumbbell shoulder press",
              muscle: .shoulders, load: .dumbbells, secondary: [.triceps, .core], unilateral: true),
        Extra(key: "behind-neck-press", name: "Press tras nuca", nameEN: "Behind-the-neck press",
              muscle: .shoulders, load: .barbell, secondary: [.triceps]),
        Extra(key: "kettlebell-press", name: "Press de hombro con pesa rusa", nameEN: "Kettlebell shoulder press",
              muscle: .shoulders, load: .dumbbells, secondary: [.triceps, .core], unilateral: true, equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "seated-lateral-raise", name: "Elevaciones laterales sentado", nameEN: "Seated lateral raise",
              muscle: .shoulders, load: .dumbbells),
        Extra(key: "leaning-lateral-raise", name: "Elevaciones laterales inclinado", nameEN: "Leaning lateral raises",
              muscle: .shoulders, load: .dumbbells, unilateral: true),
        Extra(key: "band-lateral-raise", name: "Elevaciones laterales con banda", nameEN: "Band lateral raise",
              muscle: .shoulders, load: .bodyweight, measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "plate-front-raise", name: "Elevaciones frontales con disco", nameEN: "Plate front raises",
              muscle: .shoulders, load: .dumbbells, equipment: "Disco", equipmentEN: "Plate"),
        Extra(key: "incline-rear-delt-fly", name: "Pájaros en banco inclinado", nameEN: "Incline bench rear delt fly",
              muscle: .shoulders, load: .dumbbells, secondary: [.back]),
        Extra(key: "band-external-rotation", name: "Rotación externa con banda", nameEN: "Band external rotation",
              muscle: .shoulders, load: .bodyweight, measure: .reps, unilateral: true, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "cable-internal-rotation", name: "Rotación interna en polea", nameEN: "Cable internal rotation",
              muscle: .shoulders, load: .cable, unilateral: true),
        Extra(key: "handstand-push-up", name: "Lagartijas en parada de manos", nameEN: "Handstand push-ups",
              muscle: .shoulders, load: .bodyweight, secondary: [.triceps], measure: .reps),
        Extra(key: "cable-upright-row", name: "Remo al mentón en polea", nameEN: "Cable upright row",
              muscle: .shoulders, load: .cable, secondary: [.back]),
        Extra(key: "neutral-grip-shoulder-press", name: "Press de hombro con agarre neutro", nameEN: "Neutral-grip shoulder press",
              muscle: .shoulders, load: .dumbbells, secondary: [.triceps]),
        Extra(key: "band-face-pull", name: "Face pull con banda", nameEN: "Band face pull",
              muscle: .shoulders, load: .bodyweight, secondary: [.back], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "band-shoulder-press", name: "Press de hombro con banda", nameEN: "Band shoulder press",
              muscle: .shoulders, load: .bodyweight, secondary: [.triceps], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "z-press", name: "Press Z", nameEN: "Z press",
              muscle: .shoulders, load: .barbell, secondary: [.triceps, .core]),
        Extra(key: "cuban-press", name: "Press cubano", nameEN: "Cuban press",
              muscle: .shoulders, load: .dumbbells, secondary: [.back]),
        Extra(key: "turkish-get-up", name: "Levantamiento turco", nameEN: "Turkish get-up",
              muscle: .shoulders, load: .dumbbells, secondary: [.core, .glutes], unilateral: true, equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        // Cada movimiento común con su equipo
        Extra(key: "seated-front-raise", name: "Elevaciones frontales sentado", nameEN: "Seated dumbbell front raise",
              muscle: .shoulders, load: .dumbbells),
        Extra(key: "alternating-front-raise", name: "Elevaciones frontales alternadas", nameEN: "Alternating dumbbell front raise",
              muscle: .shoulders, load: .dumbbells),
        Extra(key: "single-db-front-raise", name: "Elevación frontal con una mancuerna a dos manos", nameEN: "Two-hand dumbbell front raise",
              muscle: .shoulders, load: .dumbbells),
        Extra(key: "ez-bar-front-raise", name: "Elevaciones frontales con barra Z", nameEN: "EZ-bar front raise",
              muscle: .shoulders, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "band-front-raise", name: "Elevaciones frontales con banda", nameEN: "Band front raise",
              muscle: .shoulders, load: .bodyweight, measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "single-arm-cable-front-raise", name: "Elevaciones frontales a un brazo en polea", nameEN: "Single-arm cable front raises",
              muscle: .shoulders, load: .cable, unilateral: true),
        Extra(key: "cable-y-raise", name: "Elevación en Y en polea", nameEN: "Cable Y raise",
              muscle: .shoulders, load: .cable, secondary: [.back]),
        Extra(key: "trx-y-raise", name: "Elevación en Y en TRX", nameEN: "TRX Y raise",
              muscle: .shoulders, load: .bodyweight, secondary: [.back], measure: .reps, equipment: "TRX", equipmentEN: "TRX"),
        Extra(key: "seated-rear-delt-fly", name: "Pájaros sentado", nameEN: "Seated bent-over rear delt fly",
              muscle: .shoulders, load: .dumbbells, secondary: [.back]),
        Extra(key: "single-arm-cable-rear-delt-fly", name: "Pájaro a un brazo en polea", nameEN: "Single-arm cable rear delt fly",
              muscle: .shoulders, load: .cable, secondary: [.back], unilateral: true),
        Extra(key: "db-rear-delt-row", name: "Remo al deltoide posterior con mancuernas", nameEN: "Dumbbell rear delt row",
              muscle: .shoulders, load: .dumbbells, secondary: [.back, .biceps]),
        Extra(key: "ez-bar-upright-row", name: "Remo al mentón con barra Z", nameEN: "EZ-bar upright row",
              muscle: .shoulders, load: .barbell, secondary: [.back], equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "smith-upright-row", name: "Remo al mentón en Smith", nameEN: "Smith machine upright row",
              muscle: .shoulders, load: .machine, secondary: [.back], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "band-upright-row", name: "Remo al mentón con banda", nameEN: "Band upright row",
              muscle: .shoulders, load: .bodyweight, secondary: [.back], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "plate-loaded-shoulder-press", name: "Press de hombro en máquina de discos", nameEN: "Plate-loaded shoulder press",
              muscle: .shoulders, load: .machine, secondary: [.triceps], equipment: "Máquina de discos", equipmentEN: "Plate-loaded machine"),
        Extra(key: "cable-shoulder-press", name: "Press de hombro en polea", nameEN: "Cable shoulder press",
              muscle: .shoulders, load: .cable, secondary: [.triceps]),
        Extra(key: "smith-behind-neck-press", name: "Press tras nuca en Smith", nameEN: "Smith machine behind-the-neck press",
              muscle: .shoulders, load: .machine, secondary: [.triceps], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "alternating-db-shoulder-press", name: "Press de hombro alterno con mancuernas", nameEN: "Alternating dumbbell shoulder press",
              muscle: .shoulders, load: .dumbbells, secondary: [.triceps, .core]),
        Extra(key: "db-push-press", name: "Push press con mancuernas", nameEN: "Dumbbell push press",
              muscle: .shoulders, load: .dumbbells, secondary: [.triceps, .legs]),
        Extra(key: "elevated-pike-push-up", name: "Lagartijas en pica con pies elevados", nameEN: "Feet-elevated pike push-ups",
              muscle: .shoulders, load: .bodyweight, secondary: [.triceps], measure: .reps),
        Extra(key: "behind-back-shrug", name: "Encogimientos con barra por detrás", nameEN: "Behind-the-back barbell shrug",
              muscle: .back, load: .barbell),
        Extra(key: "incline-db-shrug", name: "Encogimientos en banco inclinado", nameEN: "Incline dumbbell shrug",
              muscle: .back, load: .dumbbells),
        // Variantes de agarre y postura.
        Extra(key: "side-lying-lateral-raise", name: "Elevaciones laterales acostado de lado", nameEN: "Side-lying lateral raises",
              muscle: .shoulders, load: .dumbbells, unilateral: true),
        Extra(key: "side-lying-rear-delt-fly", name: "Pájaro acostado de lado", nameEN: "Side-lying rear delt fly",
              muscle: .shoulders, load: .dumbbells, secondary: [.back], unilateral: true),
        Extra(key: "behind-back-cable-lateral-raise", name: "Elevaciones laterales en polea por detrás", nameEN: "Behind-the-back cable lateral raises",
              muscle: .shoulders, load: .cable, unilateral: true),
        Extra(key: "hammer-front-raise", name: "Elevaciones frontales con agarre neutro", nameEN: "Neutral-grip front raise",
              muscle: .shoulders, load: .dumbbells),
        Extra(key: "rope-front-raise", name: "Elevaciones frontales con cuerda en polea", nameEN: "Cable rope front raises",
              muscle: .shoulders, load: .cable, equipment: "Cuerda", equipmentEN: "Rope"),
        Extra(key: "wide-grip-upright-row", name: "Remo al mentón con agarre abierto", nameEN: "Wide-grip upright row",
              muscle: .shoulders, load: .barbell, secondary: [.back]),
        Extra(key: "rope-upright-row", name: "Remo al mentón con cuerda en polea", nameEN: "Cable rope upright row",
              muscle: .shoulders, load: .cable, secondary: [.back], equipment: "Cuerda", equipmentEN: "Rope"),
        Extra(key: "half-kneeling-landmine-press", name: "Press landmine de rodillas a un brazo", nameEN: "Half-kneeling landmine press",
              muscle: .shoulders, load: .barbell, secondary: [.chest, .triceps, .core], unilateral: true, equipment: "Barra en landmine", equipmentEN: "Landmine"),
    ]

    static func shouldersGuide(_ key: String) -> Guide? {
        switch key {
        case "machine-shoulder-press":
            Guide(detail: "Máquina · sentado · empuje vertical", focus: "Hombros",
                  steps: ["Ajusta el asiento para que las manijas queden a la altura de los hombros.",
                          "Espalda pegada al respaldo y abdomen firme.",
                          "Empuja las manijas hacia arriba hasta casi extender los brazos y baja despacio."],
                  mistakes: "Asiento muy alto o muy bajo. Arquear la espalda para empujar. Dejar que el peso baje de golpe.")
        case "smith-shoulder-press":
            Guide(detail: "Máquina Smith · sentado · empuje vertical", focus: "Hombros",
                  steps: ["Pon un banco vertical bajo la barra, de modo que baje frente a la cara.",
                          "Toma la barra un poco más abierta que los hombros y gírala para soltarla.",
                          "Baja hasta la barbilla y empuja hasta extender los brazos."],
                  mistakes: "Poner el banco donde la barra pega en la cara. Arquear mucho la espalda baja. Bajar la barra detrás de la nuca.")
        case "seated-overhead-press":
            Guide(detail: "Barra · sentado · empuje vertical", focus: "Hombros",
                  steps: ["Siéntate en un banco vertical dentro del rack, con la barra a la altura de la barbilla.",
                          "Toma la barra un poco más abierta que los hombros, espalda apoyada.",
                          "Empuja recto hacia arriba hasta extender los brazos y baja a la barbilla."],
                  mistakes: "Arquear mucho la espalda baja. Empujar la barra hacia adelante. Bajar a medias.")
        case "arnold-press":
            Guide(detail: "Mancuernas · sentado · empuje con giro", focus: "Hombros, parte frontal y lateral",
                  steps: ["Siéntate con la espalda apoyada y las mancuernas frente a la cara, palmas hacia ti.",
                          "Empuja hacia arriba mientras giras las palmas hacia el frente.",
                          "Termina con los brazos extendidos y regresa girando por el mismo camino."],
                  mistakes: "Arquear mucho la espalda baja. Girar tarde, cuando ya estás arriba. Bajar a medias.")
        case "cable-lateral-raise":
            Guide(detail: "Polea baja · de pie · por lado", focus: "Hombros, parte lateral",
                  steps: ["De lado a la polea baja, toma la manija con la mano de afuera, cruzando frente al cuerpo.",
                          "Con el codo un poco doblado, sube el brazo hacia el lado hasta la altura del hombro.",
                          "Baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Inclinar el cuerpo para subir el peso. Subir el hombro hacia la oreja. Pasar mucho de la altura del hombro.")
        case "machine-lateral-raise":
            Guide(detail: "Máquina · sentado · elevación lateral", focus: "Hombros, parte lateral",
                  steps: ["Ajusta el asiento para que el eje de la máquina quede a la altura de los hombros.",
                          "Apoya los brazos en las almohadillas, codos un poco doblados.",
                          "Sube los brazos hacia los lados hasta la altura de los hombros y baja despacio."],
                  mistakes: "Asiento mal ajustado. Subir los hombros hacia las orejas. Dejar que el peso baje de golpe.")
        case "front-raise":
            Guide(detail: "Mancuernas · de pie · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["De pie, una mancuerna en cada mano frente a los muslos.",
                          "Con los codos un poco doblados, sube los brazos al frente hasta la altura de los hombros.",
                          "Baja despacio, sin dejar caer el peso."],
                  mistakes: "Balancear el cuerpo para subir el peso. Subir mucho más arriba de los hombros. Arquear la espalda.")
        case "barbell-front-raise":
            Guide(detail: "Barra · de pie · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["De pie, toma la barra con las palmas hacia abajo, al ancho de los hombros.",
                          "Con los brazos casi rectos, sube la barra al frente hasta la altura de los hombros.",
                          "Baja despacio hasta los muslos."],
                  mistakes: "Balancear el cuerpo para subir la barra. Arquear la espalda. Bajar de golpe.")
        case "cable-front-raise":
            Guide(detail: "Polea baja · de pie · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["De espaldas a la polea baja, toma la barra o la cuerda entre las piernas.",
                          "Con los brazos casi rectos, súbela al frente hasta la altura de los hombros.",
                          "Baja despacio sin soltar la tensión."],
                  mistakes: "Balancear el cuerpo para subir el peso. Subir los hombros hacia las orejas. Bajar de golpe.")
        case "reverse-pec-deck":
            Guide(detail: "Máquina · sentado de frente · apertura posterior", focus: "Hombros, parte posterior",
                  steps: ["Siéntate de frente al respaldo con las manijas a la altura de los hombros.",
                          "Con los codos un poco doblados, abre los brazos hacia atrás en un arco.",
                          "Llega hasta la línea del cuerpo y regresa despacio."],
                  mistakes: "Juntar las escápulas y volverlo un remo. Subir los hombros. Despegar el pecho del respaldo.")
        case "cable-rear-delt-fly":
            Guide(detail: "Polea doble · a la altura de los hombros · apertura posterior", focus: "Hombros, parte posterior",
                  steps: ["Poleas a la altura de los hombros. Toma el cable izquierdo con la mano derecha y el derecho con la izquierda.",
                          "Con los brazos casi rectos, ábrelos hacia los lados y atrás.",
                          "Regresa despacio hasta que las manos se crucen al frente."],
                  mistakes: "Doblar los codos y volverlo un remo. Echar el cuerpo hacia atrás. Subir los hombros.")
        case "upright-row":
            Guide(detail: "Barra · de pie · jalón vertical", focus: "Hombros, parte lateral y trapecio",
                  steps: ["De pie, toma la barra con las palmas hacia ti, al ancho de los hombros o un poco más.",
                          "Sube la barra pegada al cuerpo llevando los codos hacia arriba y a los lados.",
                          "Para cuando los codos lleguen a la altura de los hombros y baja despacio."],
                  mistakes: "Tomar la barra muy cerrada. Subir los codos arriba de los hombros si te molestan. Balancear el cuerpo.")
        case "landmine-press":
            Guide(detail: "Barra en landmine · de pie · empuje inclinado", focus: "Hombros, parte frontal",
                  steps: ["De pie frente a la punta de la barra, tómala con una mano a la altura del hombro.",
                          "Pie contrario un poco adelante y abdomen firme.",
                          "Empuja la barra hacia arriba y al frente hasta extender el brazo; baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Arquear la espalda para empujar. Girar el torso. Subir el hombro hacia la oreja.")
        case "push-press":
            Guide(detail: "Barra · de pie · empuje vertical con piernas", focus: "Hombros",
                  steps: ["Barra sobre la parte alta del pecho, manos un poco más abiertas que los hombros.",
                          "Dobla un poco las rodillas, con el torso recto.",
                          "Extiende las piernas con fuerza y usa ese impulso para empujar la barra arriba.",
                          "Termina con los brazos extendidos y baja la barra al pecho con control."],
                  mistakes: "Bajar demasiado, como una sentadilla. Inclinar el torso al frente en el impulso. Arquear mucho la espalda baja arriba.")
        case "y-raise":
            Guide(detail: "Mancuernas · pecho en banco inclinado · elevación en Y", focus: "Hombros y trapecio bajo",
                  steps: ["Banco a 30°. Acuéstate boca abajo con una mancuerna ligera en cada mano.",
                          "Con los pulgares hacia arriba, sube los brazos al frente y afuera formando una Y.",
                          "Baja despacio."],
                  mistakes: "Usar demasiado peso. Subir los hombros hacia las orejas. Despegar el pecho del banco.")
        case "pike-push-up":
            Guide(detail: "Peso corporal · cadera arriba · empuje vertical", focus: "Hombros",
                  steps: ["Desde lagartija, camina con los pies hacia las manos y sube la cadera hasta formar una V invertida.",
                          "Dobla los codos y baja la cabeza hacia el piso, entre las manos.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Bajar la cadera y volverlo una lagartija normal. Abrir los codos a los lados. Bajar a medias.")
        case "single-arm-db-shoulder-press":
            Guide(detail: "Mancuerna · de pie · un brazo · empuje vertical", focus: "Hombros",
                  steps: ["De pie, sostén una mancuerna a la altura del hombro; la otra mano en la cintura.",
                          "Aprieta el abdomen y empuja la mancuerna recta hacia arriba hasta extender el brazo.",
                          "Baja despacio al hombro. Termina las reps y cambia de lado."],
                  mistakes: "Inclinarte hacia el lado contrario para empujar. Arquear la espalda baja. Bajar a medias.")
        case "behind-neck-press":
            Guide(detail: "Barra · de pie · detrás de la cabeza", focus: "Hombros",
                  steps: ["Pon la barra sobre los trapecios, como en sentadilla, con las manos más abiertas que los hombros.",
                          "Empuja la barra recta hacia arriba hasta extender los brazos, con la cabeza un poco al frente.",
                          "Baja despacio detrás de la cabeza, solo hasta donde tus hombros lo permitan sin molestia."],
                  mistakes: "Bajar la barra hasta el cuello si el hombro molesta. Usar mucho peso. Arquear la espalda baja.")
        case "kettlebell-press":
            Guide(detail: "Pesa rusa · de pie · un brazo · empuje vertical", focus: "Hombros",
                  steps: ["Sostén la pesa rusa en el hombro con la bola apoyada en el antebrazo y el codo pegado.",
                          "Aprieta el abdomen y los glúteos y empuja la pesa recta hacia arriba hasta extender el brazo.",
                          "Baja despacio al hombro. Termina las reps y cambia de lado."],
                  mistakes: "Doblar la muñeca hacia atrás. Inclinarte hacia un lado para empujar. Dejar que la pesa caiga de golpe al hombro.")
        case "seated-lateral-raise":
            Guide(detail: "Mancuernas · sentado · elevación lateral", focus: "Hombros, parte lateral",
                  steps: ["Siéntate en la orilla de un banco con una mancuerna en cada mano a los lados.",
                          "Con los codos un poco doblados, sube los brazos hacia los lados hasta la altura de los hombros.",
                          "Baja despacio sin dejar que las mancuernas descansen en el banco."],
                  mistakes: "Balancear el torso para subirlas. Subir los hombros hacia las orejas. Pasar las manos más arriba de los hombros.")
        case "leaning-lateral-raise":
            Guide(detail: "Mancuerna · de pie inclinado · un brazo", focus: "Hombros, parte lateral",
                  steps: ["Toma un poste con una mano y deja que el cuerpo se incline hacia el lado contrario.",
                          "Con la mancuerna en la mano libre y el codo un poco doblado, sube el brazo hacia el lado hasta la altura del hombro.",
                          "Baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Jalar con la mano del poste para ayudarte. Subir el hombro hacia la oreja. Usar tanto peso que el cuerpo se mueve.")
        case "band-lateral-raise":
            Guide(detail: "Banda · de pie · elevación lateral", focus: "Hombros, parte lateral",
                  steps: ["Pisa la banda con los pies al ancho de la cadera y toma un extremo en cada mano.",
                          "Con los codos un poco doblados, sube los brazos hacia los lados hasta la altura de los hombros.",
                          "Baja despacio, sin dejar que la banda te jale."],
                  mistakes: "Subir los hombros hacia las orejas. Balancear el torso. Soltar la tensión de golpe al bajar.")
        case "plate-front-raise":
            Guide(detail: "Disco · de pie · elevación al frente", focus: "Hombros, parte frontal",
                  steps: ["De pie, sostén un disco con las dos manos frente a los muslos.",
                          "Con los brazos casi rectos, sube el disco al frente hasta la altura de los ojos.",
                          "Baja despacio hasta los muslos."],
                  mistakes: "Echar la espalda atrás para subirlo. Balancear el disco con impulso. Subirlo más arriba de la cabeza.")
        case "incline-rear-delt-fly":
            Guide(detail: "Mancuernas · pecho en el banco · apertura", focus: "Hombro posterior",
                  steps: ["Banco a 30–45°. Acuéstate boca abajo con el pecho en el respaldo y una mancuerna en cada mano colgando.",
                          "Con los codos un poco doblados, abre los brazos hacia los lados hasta la altura de los hombros.",
                          "Baja despacio sin despegar el pecho del banco."],
                  mistakes: "Despegar el pecho del banco para darte impulso. Juntar las escápulas y volverlo un remo. Usar demasiado peso.")
        case "band-external-rotation":
            Guide(detail: "Banda · de lado · un brazo", focus: "Manguito rotador",
                  steps: ["Amarra la banda a la altura del codo y párate de lado, con la mano más lejana tomándola.",
                          "Pega el codo al costado, doblado a 90°, con el antebrazo cruzando el abdomen.",
                          "Gira el antebrazo hacia afuera sin despegar el codo y regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Despegar el codo del cuerpo. Girar el torso en lugar del brazo. Usar una banda tan dura que el movimiento se acorta.")
        case "cable-internal-rotation":
            Guide(detail: "Polea a la altura del codo · de lado · un brazo", focus: "Manguito rotador",
                  steps: ["Párate de lado a la polea y toma el estribo con la mano más cercana.",
                          "Pega el codo al costado, doblado a 90°, con el antebrazo apuntando hacia la polea.",
                          "Gira el antebrazo hacia el abdomen sin despegar el codo y regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Despegar el codo del cuerpo. Girar el torso en lugar del brazo. Usar tanto peso que el movimiento se vuelve un jalón.")
        case "handstand-push-up":
            Guide(detail: "Peso corporal · de cabeza contra la pared · empuje vertical", focus: "Hombros y tríceps",
                  steps: ["Ponte de manos con los talones apoyados en la pared y las manos un poco más abiertas que los hombros.",
                          "Dobla los codos y baja la cabeza despacio hasta casi tocar el piso.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Dejar caer la cabeza de golpe al piso. Arquear mucho la espalda. Abrir los codos a los lados.")
        case "cable-upright-row":
            Guide(detail: "Polea baja con barra · de pie · jalón hacia arriba", focus: "Hombros y trapecios",
                  steps: ["Toma la barra de la polea baja con las palmas hacia ti, al ancho de los hombros.",
                          "Sube la barra pegada al cuerpo llevando los codos hacia afuera y arriba.",
                          "Para cuando los codos lleguen a la altura de los hombros y baja despacio."],
                  mistakes: "Subir los codos más arriba de los hombros: molesta el hombro. Encoger los hombros. Echar el cuerpo atrás.")
        case "neutral-grip-shoulder-press":
            Guide(detail: "Mancuernas · sentado · palmas hacia adentro", focus: "Hombros, parte frontal",
                  steps: ["Siéntate en un banco casi vertical con las mancuernas a la altura de los hombros y las palmas mirándose.",
                          "Con los codos al frente, empuja las mancuernas hacia arriba hasta extender los brazos.",
                          "Baja despacio hasta los hombros sin girar las palmas."],
                  mistakes: "Arquear la espalda baja. Abrir los codos a los lados. Bajar a medias.")
        case "band-face-pull":
            Guide(detail: "Banda · a la altura de la cara · jalón", focus: "Hombro posterior y espalda alta",
                  steps: ["Amarra la banda a la altura de la cara y toma un extremo en cada mano, palmas hacia abajo.",
                          "Jala hacia la cara separando las manos, con los codos altos.",
                          "Junta las escápulas un segundo y regresa despacio."],
                  mistakes: "Bajar los codos y volverlo un remo. Echar el cuerpo atrás. Soltar la tensión de golpe.")
        case "band-shoulder-press":
            Guide(detail: "Banda · de pie · empuje vertical", focus: "Hombros",
                  steps: ["Pisa la banda y toma un extremo en cada mano a la altura de los hombros.",
                          "Aprieta el abdomen y empuja las manos hacia arriba hasta extender los brazos.",
                          "Baja despacio a los hombros."],
                  mistakes: "Arquear la espalda baja. Dejar que la banda baje de golpe. Empujar hacia adelante en lugar de hacia arriba.")
        case "z-press":
            Guide(detail: "Barra · sentado en el piso · empuje vertical", focus: "Hombros y abdomen",
                  steps: ["Siéntate en el piso dentro del rack, con las piernas estiradas y la barra a la altura de la barbilla.",
                          "Con la espalda recta y el abdomen firme, empuja la barra hacia arriba hasta extender los brazos.",
                          "Baja despacio a la barbilla."],
                  mistakes: "Redondear la espalda baja. Echarte hacia atrás para empujar. Usar el peso de tu press de pie.")
        case "cuban-press":
            Guide(detail: "Mancuernas · de pie · remo, giro y empuje", focus: "Manguito rotador y hombros",
                  steps: ["Con mancuernas ligeras, sube los codos hacia los lados hasta la altura de los hombros, como en remo al mentón.",
                          "Sin bajar los codos, gira los antebrazos hacia arriba hasta que queden verticales.",
                          "Empuja las mancuernas hacia arriba, y regresa paso por paso."],
                  mistakes: "Usar mucho peso: es para el manguito rotador. Bajar los codos al girar. Hacerlo rápido.")
        case "turkish-get-up":
            Guide(detail: "Pesa rusa · del piso a de pie · brazo arriba", focus: "Hombros y abdomen",
                  steps: ["Acostado, con la pesa rusa arriba en una mano y la rodilla de ese lado doblada, apóyate en el otro codo y luego en la mano.",
                          "Sube la cadera, pasa la pierna estirada por debajo hasta quedar con esa rodilla en el piso y endereza el torso.",
                          "Ponte de pie como en una zancada, con la pesa siempre arriba y la vista en ella.",
                          "Regresa al piso por los mismos pasos. Termina las reps y cambia de lado."],
                  mistakes: "Doblar el codo del brazo de la pesa. Perder de vista la pesa. Apurarte entre un paso y otro.")
        case "seated-front-raise":
            Guide(detail: "Mancuernas · sentado · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["Siéntate al borde de un banco con la espalda recta y una mancuerna en cada mano a los lados.",
                          "Con los codos un poco doblados, sube los brazos al frente hasta la altura de los hombros.",
                          "Baja despacio sin dejar caer el peso."],
                  mistakes: "Echar el torso atrás para subir el peso. Subir mucho más arriba de los hombros. Bajar de golpe.")
        case "alternating-front-raise":
            Guide(detail: "Mancuernas · de pie · un brazo y luego el otro", focus: "Hombros, parte frontal",
                  steps: ["De pie, una mancuerna en cada mano frente a los muslos.",
                          "Sube un brazo al frente hasta la altura del hombro, con el codo un poco doblado.",
                          "Bájalo despacio y sube el otro. Cada subida cuenta como una rep de ese lado."],
                  mistakes: "Balancear el cuerpo para subir el peso. Girar el torso hacia el brazo que sube. Bajar de golpe.")
        case "single-db-front-raise":
            Guide(detail: "Una mancuerna a dos manos · de pie · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["De pie, toma una mancuerna por los extremos con las dos manos, frente a los muslos.",
                          "Con los brazos casi rectos, súbela al frente hasta la altura de los ojos.",
                          "Baja despacio hasta los muslos."],
                  mistakes: "Balancear el cuerpo para subir la mancuerna. Arquear la espalda. Bajar de golpe.")
        case "ez-bar-front-raise":
            Guide(detail: "Barra Z · de pie · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["De pie, toma la barra Z por la parte inclinada con las palmas hacia abajo.",
                          "Con los brazos casi rectos, sube la barra al frente hasta la altura de los hombros.",
                          "Baja despacio hasta los muslos."],
                  mistakes: "Balancear el cuerpo para subir la barra. Arquear la espalda. Bajar de golpe.")
        case "band-front-raise":
            Guide(detail: "Banda · de pie · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["Pisa la banda con los dos pies y toma un extremo en cada mano, frente a los muslos.",
                          "Con los codos un poco doblados, sube los brazos al frente hasta la altura de los hombros.",
                          "Baja despacio sin dejar que la banda te jale."],
                  mistakes: "Echar el cuerpo atrás para subir. Subir los hombros hacia las orejas. Soltar la banda de golpe.")
        case "single-arm-cable-front-raise":
            Guide(detail: "Polea baja · de pie · un brazo · elevación frontal", focus: "Hombros, parte frontal",
                  steps: ["De espaldas a la polea baja, toma el estribo con una mano y deja que el cable pase a un lado de la pierna.",
                          "Con el brazo casi recto, súbelo al frente hasta la altura del hombro.",
                          "Baja despacio sin soltar la tensión. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para subir el peso. Subir el hombro hacia la oreja. Bajar de golpe.")
        case "cable-y-raise":
            Guide(detail: "Polea baja doble · de pie · elevación en Y", focus: "Hombros, parte lateral",
                  steps: ["Entre dos poleas bajas, toma el cable izquierdo con la mano derecha y el derecho con la izquierda, cruzados frente a la cadera.",
                          "Con los brazos casi rectos, súbelos hacia arriba y afuera formando una Y.",
                          "Baja despacio hasta cruzar otra vez los cables."],
                  mistakes: "Arquear la espalda para subir. Subir los hombros hacia las orejas. Usar tanto peso que los brazos se doblen.")
        case "trx-y-raise":
            Guide(detail: "TRX · inclinado hacia atrás · elevación en Y", focus: "Hombros y trapecio bajo",
                  steps: ["Toma las manijas del TRX de frente al ancla, brazos estirados al frente, y camina con los pies hasta quedar inclinado hacia atrás.",
                          "Con el cuerpo recto como plancha y los brazos casi rectos, súbelos hacia arriba y afuera formando una Y.",
                          "Regresa despacio a los brazos al frente. Entre más inclinado, más difícil."],
                  mistakes: "Doblar la cadera. Doblar los codos y volverlo un remo. Dejarte caer de regreso.")
        case "seated-rear-delt-fly":
            Guide(detail: "Mancuernas · sentado inclinado al frente · apertura", focus: "Hombros, parte posterior",
                  steps: ["Siéntate al borde de un banco e inclina el pecho hacia los muslos, con las mancuernas colgando junto a los tobillos.",
                          "Con los codos un poco doblados, abre los brazos hacia los lados hasta la línea de los hombros.",
                          "Baja despacio sin levantar el pecho."],
                  mistakes: "Levantar el torso para subir el peso. Juntar las escápulas y volverlo un remo. Usar mucho peso.")
        case "single-arm-cable-rear-delt-fly":
            Guide(detail: "Polea a la altura del hombro · de pie · un brazo · apertura posterior", focus: "Hombros, parte posterior",
                  steps: ["De lado a la polea, a la altura del hombro, toma el estribo con la mano más lejana, cruzando frente al pecho.",
                          "Con el brazo casi recto, ábrelo hacia el lado y atrás hasta la línea del cuerpo.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para mover el peso. Doblar el codo y volverlo un remo. Subir el hombro hacia la oreja.")
        case "db-rear-delt-row":
            Guide(detail: "Mancuernas · inclinado · codos abiertos · remo", focus: "Hombro posterior y espalda alta",
                  steps: ["Inclínate desde la cadera con la espalda recta y las mancuernas colgando, palmas hacia atrás.",
                          "Jala las mancuernas hacia arriba con los codos bien abiertos, hasta la altura del pecho.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Pegar los codos al cuerpo y volverlo un remo normal. Levantar el torso con impulso. Redondear la espalda.")
        case "ez-bar-upright-row":
            Guide(detail: "Barra Z · de pie · jalón hacia arriba", focus: "Hombros y trapecios",
                  steps: ["De pie, toma la barra Z por la parte inclinada con las palmas hacia ti.",
                          "Sube la barra pegada al cuerpo llevando los codos hacia afuera y arriba, hasta la altura del pecho.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Subir los codos más arriba de los hombros si molesta. Balancear el cuerpo. Tomar la barra muy cerrada.")
        case "smith-upright-row":
            Guide(detail: "Máquina Smith · de pie · jalón hacia arriba", focus: "Hombros y trapecios",
                  steps: ["Pon la barra de la Smith a la altura de los muslos y tómala con las palmas hacia ti, al ancho de los hombros.",
                          "Gira la barra para soltarla y súbela pegada al cuerpo llevando los codos hacia afuera y arriba.",
                          "Llega a la altura del pecho y baja despacio."],
                  mistakes: "Pararte lejos de la barra. Subir los codos más arriba de los hombros si molesta. Balancear el cuerpo.")
        case "band-upright-row":
            Guide(detail: "Banda · de pie · jalón hacia arriba", focus: "Hombros y trapecios",
                  steps: ["Pisa la banda con los dos pies y toma los extremos con las palmas hacia ti, frente a los muslos.",
                          "Sube las manos pegadas al cuerpo llevando los codos hacia afuera y arriba, hasta la altura del pecho.",
                          "Baja despacio sin dejar que la banda te jale."],
                  mistakes: "Subir los codos más arriba de los hombros si molesta. Echar el cuerpo atrás. Soltar la banda de golpe.")
        case "plate-loaded-shoulder-press":
            Guide(detail: "Máquina de discos · sentado · empuje vertical", focus: "Hombros",
                  steps: ["Carga los discos en los dos brazos de la máquina y ajusta el asiento para que las manijas queden a la altura de los hombros.",
                          "Espalda pegada al respaldo y abdomen firme.",
                          "Empuja las manijas hacia arriba hasta casi extender los brazos y baja despacio. Puedes empujar con los dos o uno a la vez."],
                  mistakes: "Cargar un lado más que el otro. Arquear la espalda para empujar. Dejar que el peso baje de golpe.")
        case "cable-shoulder-press":
            Guide(detail: "Polea baja doble · de pie · empuje vertical", focus: "Hombros",
                  steps: ["Entre dos poleas bajas, toma un estribo en cada mano y súbelos a la altura de los hombros.",
                          "Con el abdomen firme, empuja hacia arriba hasta extender los brazos.",
                          "Baja despacio a la altura de los hombros sin soltar la tensión."],
                  mistakes: "Arquear mucho la espalda baja. Dejar que los cables te jalen los brazos hacia atrás. Bajar a medias.")
        case "smith-behind-neck-press":
            Guide(detail: "Máquina Smith · sentado · detrás de la cabeza", focus: "Hombros",
                  steps: ["Pon un banco vertical bajo la barra, un poco adelante, de modo que la barra baje detrás de la cabeza.",
                          "Toma la barra más abierta que los hombros y gírala para soltarla.",
                          "Baja detrás de la cabeza solo hasta donde tus hombros lo permitan sin molestia y empuja hasta extender los brazos."],
                  mistakes: "Bajar la barra hasta el cuello si el hombro molesta. Usar mucho peso. Echar la cabeza muy al frente.")
        case "alternating-db-shoulder-press":
            Guide(detail: "Mancuernas · sentado · un brazo y luego el otro", focus: "Hombros",
                  steps: ["Siéntate con la espalda apoyada y las dos mancuernas a la altura de los hombros.",
                          "Empuja una mancuerna hacia arriba hasta extender el brazo; la otra se queda abajo, firme.",
                          "Bájala despacio y empuja la otra. Cada empuje cuenta como una rep de ese lado."],
                  mistakes: "Inclinarte hacia el lado que empuja. Dejar caer la mancuerna que espera. Arquear la espalda baja.")
        case "db-push-press":
            Guide(detail: "Mancuernas · de pie · impulso de piernas", focus: "Hombros y tríceps",
                  steps: ["De pie, con las mancuernas en los hombros y los pies al ancho de la cadera.",
                          "Dobla un poco las rodillas y extiéndelas rápido para impulsar las mancuernas hacia arriba.",
                          "Termina de empujar con los brazos hasta extenderlos y baja controlado a los hombros."],
                  mistakes: "Bajar demasiado, como sentadilla. Echar el torso atrás. Bajar las mancuernas de golpe a los hombros.")
        case "elevated-pike-push-up":
            Guide(detail: "Peso corporal · pies en un banco · empuje vertical", focus: "Hombros",
                  steps: ["Pon los pies en un banco o cajón y las manos en el piso, un poco más abiertas que los hombros.",
                          "Camina con las manos hacia el banco y sube la cadera hasta que el torso quede casi vertical.",
                          "Dobla los codos y baja la cabeza hacia el piso, entre las manos; empuja hasta extender los brazos."],
                  mistakes: "Bajar la cadera y volverlo una lagartija. Abrir los codos a los lados. Bajar a medias.")
        case "behind-back-shrug":
            Guide(detail: "Barra · de pie · detrás de la cadera", focus: "Trapecios",
                  steps: ["De espaldas a un rack, toma la barra detrás de la cadera con las palmas hacia atrás, al ancho de los hombros.",
                          "Con los brazos rectos, sube los hombros hacia las orejas lo más alto que puedas.",
                          "Sostén un segundo arriba y baja despacio."],
                  mistakes: "Doblar los codos para jalar. Girar los hombros en círculo. Inclinarte al frente.")
        case "incline-db-shrug":
            Guide(detail: "Mancuernas · pecho en banco inclinado · encogimiento", focus: "Trapecios, parte media",
                  steps: ["Acuéstate boca abajo en un banco inclinado con una mancuerna en cada mano, brazos colgando.",
                          "Con los brazos rectos, sube los hombros hacia atrás y arriba, juntando las escápulas.",
                          "Sostén un segundo y baja despacio."],
                  mistakes: "Doblar los codos y volverlo un remo. Despegar el pecho del banco. Hacerlo rápido.")
        case "side-lying-lateral-raise":
            Guide(detail: "Mancuerna · acostado de lado en banco", focus: "Deltoide lateral",
                  steps: ["Acuéstate de lado en un banco plano o inclinado, apoyado en el codo o con la cabeza sobre el brazo de abajo.",
                          "Toma la mancuerna con el brazo de arriba, junto al muslo.",
                          "Sube el brazo con el codo un poco doblado hasta que apunte al techo.",
                          "Baja despacio hasta el muslo y cambia de lado al terminar."],
                  mistakes: "Girar el cuerpo hacia atrás para subir. Subir con impulso. Usar tanto peso que el codo se dobla mucho.")
        case "side-lying-rear-delt-fly":
            Guide(detail: "Mancuerna · acostado de lado · brazo de arriba", focus: "Deltoide posterior",
                  steps: ["Acuéstate de lado en un banco con la cabeza apoyada.",
                          "Toma la mancuerna con el brazo de arriba, frente al pecho y cerca del banco.",
                          "Sube el brazo casi recto hasta que apunte al techo, como si abrieras una puerta.",
                          "Baja despacio y cambia de lado al terminar."],
                  mistakes: "Rodar el tronco hacia atrás. Doblar el codo para jalar como remo. Usar tanto peso que el hombro sube a la oreja.")
        case "behind-back-cable-lateral-raise":
            Guide(detail: "Polea baja · cable por detrás · un brazo", focus: "Deltoide lateral",
                  steps: ["Ponte de lado a la polea baja y toma el estribo con la mano más lejana, pasando el cable por detrás de ti.",
                          "Párate derecho con el brazo junto al muslo.",
                          "Sube el brazo hacia el lado con el codo un poco doblado hasta la altura del hombro.",
                          "Baja despacio y cambia de lado al terminar."],
                  mistakes: "Inclinarse lejos de la polea. Subir más alto que el hombro. Soltar el peso de golpe abajo.")
        case "hammer-front-raise":
            Guide(detail: "Mancuernas · palmas viéndose · de pie", focus: "Deltoide frontal",
                  steps: ["De pie, toma una mancuerna en cada mano con las palmas viéndose entre sí.",
                          "Con los brazos casi rectos, súbelos al frente hasta la altura de los hombros.",
                          "Mantén los pulgares hacia arriba durante todo el movimiento.",
                          "Baja despacio hasta los muslos."],
                  mistakes: "Echarse para atrás para subir. Subir por encima de la cabeza. Usar impulso.")
        case "rope-front-raise":
            Guide(detail: "Polea baja · cuerda · de espaldas a la torre", focus: "Deltoide frontal",
                  steps: ["Pon la cuerda en la polea baja y párate de espaldas a la torre, con el cable entre las piernas.",
                          "Toma la cuerda con las dos manos frente a los muslos.",
                          "Sube los brazos casi rectos al frente hasta la altura de los hombros.",
                          "Baja despacio sin que el peso toque abajo."],
                  mistakes: "Echarse para atrás para subir. Doblar los codos. Subir más alto que los hombros.")
        case "wide-grip-upright-row":
            Guide(detail: "Barra · manos más abiertas que los hombros", focus: "Deltoide lateral, trapecio",
                  steps: ["Toma la barra con las manos más abiertas que los hombros.",
                          "De pie, con la barra frente a los muslos, sube jalando con los codos hacia los lados.",
                          "Detente cuando los codos lleguen a la altura de los hombros.",
                          "Baja despacio."],
                  mistakes: "Subir los codos más alto que los hombros. Echarse para atrás. Jalar con las muñecas en lugar de los codos.")
        case "rope-upright-row":
            Guide(detail: "Polea baja · cuerda · de pie", focus: "Deltoide lateral, trapecio",
                  steps: ["Pon la cuerda en la polea baja y tómala con las dos manos.",
                          "Párate derecho frente a la polea.",
                          "Jala la cuerda hacia el pecho con los codos hacia los lados, separando las manos.",
                          "Detente con los codos a la altura de los hombros y baja despacio."],
                  mistakes: "Subir los codos más alto que los hombros. Echarse para atrás. Dejar que el peso baje de golpe.")
        case "half-kneeling-landmine-press":
            Guide(detail: "Landmine · media rodilla · un brazo", focus: "Hombro, pecho alto y abdomen",
                  steps: ["Ponte con la rodilla del lado que empuja en el piso y el otro pie al frente.",
                          "Toma la punta de la barra con una mano, a la altura del hombro.",
                          "Empuja hacia arriba y al frente hasta estirar el brazo, sin arquear la espalda.",
                          "Baja despacio al hombro y cambia de lado al terminar."],
                  mistakes: "Arquear la espalda baja. Inclinarse de lado. Dejar caer la barra sobre el hombro.")
        default:
            nil
        }
    }
}
