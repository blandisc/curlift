import Foundation
import CenitDesign

// La biblioteca ampliada: abdomen, cuerpo completo y cardio (62 ejercicios; 10 de ellos de Free Exercise DB, 19 y 7
// variantes de postura de la tanda 16, sumados). Ver `LibraryCatalog.more`.
extension LibraryCatalog {
    static let coreAndCardio: [Extra] = [
        Extra(key: "side-plank", name: "Plancha lateral", nameEN: "Side plank", muscle: .core, load: .bodyweight, measure: .time),
        Extra(key: "hollow-hold", name: "Posición de canoa", nameEN: "Hollow hold", muscle: .core, load: .bodyweight,
              measure: .time),
        Extra(key: "cable-crunch", name: "Crunch en polea", nameEN: "Cable crunch", muscle: .core, load: .cable),
        Extra(key: "machine-crunch", name: "Crunch en máquina", nameEN: "Machine crunch", muscle: .core, load: .machine),
        Extra(key: "decline-crunch", name: "Abdominales en banco declinado", nameEN: "Decline crunch", muscle: .core,
              load: .bodyweight, measure: .reps),
        Extra(key: "sit-up", name: "Abdominales completos", nameEN: "Sit-ups", muscle: .core, load: .bodyweight, measure: .reps),
        Extra(key: "bicycle-crunch", name: "Abdominales bicicleta", nameEN: "Bicycle crunches", muscle: .core, load: .bodyweight,
              measure: .reps),
        Extra(key: "reverse-crunch", name: "Abdominales inversos", nameEN: "Reverse crunch", muscle: .core, load: .bodyweight,
              measure: .reps),
        Extra(key: "v-up", name: "Abdominales en V", nameEN: "V-ups", muscle: .core, load: .bodyweight, measure: .reps),
        Extra(key: "lying-leg-raise", name: "Elevación de piernas acostado", nameEN: "Lying leg raise", muscle: .core,
              load: .bodyweight, measure: .reps),
        Extra(key: "hanging-knee-raise", name: "Elevación de rodillas colgado", nameEN: "Hanging knee raise", muscle: .core,
              load: .bodyweight, measure: .reps),
        Extra(key: "toes-to-bar", name: "Pies a la barra", nameEN: "Toes to bar", muscle: .core, load: .bodyweight,
              secondary: [.back], measure: .reps),
        Extra(key: "ab-wheel", name: "Rueda abdominal", nameEN: "Ab wheel rollout", muscle: .core, load: .bodyweight,
              secondary: [.shoulders], measure: .reps, equipment: "Rueda", equipmentEN: "Ab wheel"),
        Extra(key: "russian-twist", name: "Giros rusos", nameEN: "Russian twist", muscle: .core, load: .dumbbells,
              equipment: "Disco", equipmentEN: "Plate"),
        Extra(key: "cable-woodchop", name: "Leñador en polea", nameEN: "Cable woodchop", muscle: .core, load: .cable,
              unilateral: true),
        Extra(key: "pallof-press", name: "Press Pallof", nameEN: "Pallof press", muscle: .core, load: .cable, unilateral: true),
        Extra(key: "dead-bug", name: "Dead bug", nameEN: "Dead bug", muscle: .core, load: .bodyweight, measure: .reps),
        Extra(key: "bird-dog", name: "Bird dog", nameEN: "Bird dog", muscle: .core, load: .bodyweight,
              secondary: [.back, .glutes], measure: .reps),
        Extra(key: "stomach-vacuum", name: "Vacío abdominal", nameEN: "Stomach vacuum", muscle: .core, load: .bodyweight,
              measure: .time),
        Extra(key: "side-bend", name: "Inclinaciones laterales con mancuerna", nameEN: "Dumbbell side bend", muscle: .core,
              load: .dumbbells, unilateral: true),
        Extra(key: "farmer-walk", name: "Paseo del granjero", nameEN: "Farmer's walk", muscle: .core, load: .dumbbells,
              secondary: [.back, .legs], measure: .weightAndTime),
        Extra(key: "elliptical", name: "Elíptica", nameEN: "Elliptical", muscle: .cardio, load: .machine, measure: .time),
        Extra(key: "stair-climber", name: "Escaladora", nameEN: "Stair climber", muscle: .cardio, load: .machine,
              secondary: [.legs], measure: .time),
        Extra(key: "battle-ropes", name: "Cuerdas de batalla", nameEN: "Battle ropes", muscle: .cardio, load: .bodyweight,
              secondary: [.shoulders], measure: .time),
        Extra(key: "mountain-climber", name: "Escaladores", nameEN: "Mountain climbers", muscle: .cardio, load: .bodyweight,
              secondary: [.core], measure: .time),
        Extra(key: "jumping-jacks", name: "Saltos de tijera", nameEN: "Jumping jacks", muscle: .cardio, load: .bodyweight,
              measure: .time),
        // Free Exercise DB: los de abdomen, cuerpo completo y cardio que la biblioteca no tenía.
        Extra(key: "oblique-crunch", name: "Crunch oblicuo", nameEN: "Oblique crunch", muscle: .core, load: .bodyweight,
              measure: .reps, unilateral: true),
        Extra(key: "heel-touch", name: "Toques de talón", nameEN: "Heel touches", muscle: .core, load: .bodyweight,
              measure: .reps),
        Extra(key: "flutter-kicks", name: "Tijeras acostado", nameEN: "Flutter kicks", muscle: .core, load: .bodyweight,
              measure: .time),
        Extra(key: "bench-knee-tuck", name: "Rodillas al pecho en banco", nameEN: "Seated bench knee tuck", muscle: .core,
              load: .bodyweight, measure: .reps),
        Extra(key: "ball-crunch", name: "Crunch en pelota", nameEN: "Stability ball crunch", muscle: .core, load: .bodyweight,
              measure: .reps, equipment: "Pelota", equipmentEN: "Stability ball"),
        Extra(key: "ball-knee-tuck", name: "Rodillas al pecho en pelota", nameEN: "Stability ball knee tuck", muscle: .core,
              load: .bodyweight, secondary: [.shoulders], measure: .reps, equipment: "Pelota", equipmentEN: "Stability ball"),
        Extra(key: "landmine-rotation", name: "Rotación con landmine", nameEN: "Landmine rotation", muscle: .core,
              load: .barbell, secondary: [.shoulders], equipment: "Barra en landmine", equipmentEN: "Landmine"),
        Extra(key: "med-ball-slam", name: "Slam con balón medicinal", nameEN: "Medicine ball slam", muscle: .core,
              load: .dumbbells, secondary: [.shoulders, .back], equipment: "Balón medicinal", equipmentEN: "Medicine ball"),
        Extra(key: "wall-ball", name: "Wall ball", nameEN: "Wall ball", muscle: .legs, load: .dumbbells,
              secondary: [.shoulders, .glutes], equipment: "Balón medicinal", equipmentEN: "Medicine ball"),
        Extra(key: "recumbent-bike", name: "Bicicleta reclinada", nameEN: "Recumbent bike", muscle: .cardio, load: .machine,
              measure: .time),
        // Lo común de abdomen, cuerpo completo y cardio que faltaba.
        Extra(key: "plank-shoulder-tap", name: "Toques de hombro en plancha", nameEN: "Plank shoulder taps", muscle: .core,
              load: .bodyweight, secondary: [.shoulders], measure: .reps),
        Extra(key: "plank-up-down", name: "Plancha arriba-abajo", nameEN: "Plank up-downs", muscle: .core, load: .bodyweight,
              secondary: [.shoulders, .triceps], measure: .reps),
        Extra(key: "weighted-plank", name: "Plancha con disco", nameEN: "Weighted plank", muscle: .core, load: .bodyweight,
              measure: .weightAndTime, equipment: "Disco", equipmentEN: "Plate"),
        Extra(key: "weighted-crunch", name: "Abdominales con disco", nameEN: "Weighted crunch", muscle: .core, load: .bodyweight,
              equipment: "Disco", equipmentEN: "Plate"),
        Extra(key: "windshield-wipers", name: "Limpiaparabrisas", nameEN: "Windshield wipers", muscle: .core, load: .bodyweight,
              measure: .reps),
        Extra(key: "toe-touch", name: "Toques de puntas", nameEN: "Toe touches", muscle: .core, load: .bodyweight,
              measure: .reps),
        Extra(key: "torso-rotation-machine", name: "Rotación de torso en máquina", nameEN: "Torso rotation machine",
              muscle: .core, load: .machine, unilateral: true),
        Extra(key: "hanging-oblique-knee-raise", name: "Elevación de rodillas oblicua colgado",
              nameEN: "Hanging oblique knee raise", muscle: .core, load: .bodyweight, measure: .reps),
        Extra(key: "suitcase-carry", name: "Paseo de maleta", nameEN: "Suitcase carry", muscle: .core, load: .dumbbells,
              secondary: [.back], measure: .weightAndTime, unilateral: true),
        Extra(key: "kb-windmill", name: "Molino con pesa rusa", nameEN: "Kettlebell windmill", muscle: .core, load: .dumbbells,
              secondary: [.shoulders], unilateral: true, equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "barbell-thruster", name: "Thruster con barra", nameEN: "Barbell thruster", muscle: .legs, load: .barbell,
              secondary: [.shoulders, .glutes, .triceps]),
        Extra(key: "sled-pull", name: "Arrastre de trineo", nameEN: "Sled pull", muscle: .legs, load: .machine,
              secondary: [.back, .glutes], measure: .weightAndTime, equipment: "Trineo", equipmentEN: "Sled"),
        Extra(key: "bear-crawl", name: "Caminata de oso", nameEN: "Bear crawl", muscle: .core, load: .bodyweight,
              secondary: [.shoulders, .legs], measure: .time),
        Extra(key: "ski-erg", name: "Ergómetro de esquí", nameEN: "Ski erg", muscle: .cardio, load: .machine,
              secondary: [.back, .triceps, .core], measure: .time),
        Extra(key: "high-knees", name: "Rodillas arriba", nameEN: "High knees", muscle: .cardio, load: .bodyweight,
              secondary: [.legs, .core], measure: .time),
        Extra(key: "butt-kicks", name: "Talones al glúteo", nameEN: "Butt kicks", muscle: .cardio, load: .bodyweight,
              secondary: [.legs], measure: .time),
        Extra(key: "skater-jump", name: "Saltos de patinador", nameEN: "Skater jumps", muscle: .cardio, load: .bodyweight,
              secondary: [.legs, .glutes], measure: .time),
        Extra(key: "boxing-bag", name: "Costal de box", nameEN: "Heavy bag", muscle: .cardio, load: .bodyweight,
              secondary: [.shoulders, .core], measure: .time, equipment: "Costal", equipmentEN: "Heavy bag"),
        Extra(key: "hiking", name: "Senderismo", nameEN: "Hiking", muscle: .cardio, load: .bodyweight, secondary: [.legs],
              measure: .time, equipment: "Sendero", equipmentEN: "Trail"),
        // Tanda 16: variantes de agarre y postura
        Extra(key: "high-plank", name: "Plancha con brazos estirados", nameEN: "High plank",
              muscle: .core, load: .bodyweight, secondary: [.shoulders], measure: .time),
        Extra(key: "side-plank-hip-dip", name: "Plancha lateral con bajada de cadera", nameEN: "Side plank hip dip",
              muscle: .core, load: .bodyweight, measure: .reps, unilateral: true),
        Extra(key: "legs-up-crunch", name: "Crunch con piernas elevadas", nameEN: "Legs-up crunch",
              muscle: .core, load: .bodyweight, measure: .reps),
        Extra(key: "standing-cable-crunch", name: "Crunch en polea de pie", nameEN: "Standing cable crunch",
              muscle: .core, load: .cable),
        Extra(key: "plank-leg-raise", name: "Plancha con elevación de pierna", nameEN: "Plank with leg raise",
              muscle: .core, load: .bodyweight, secondary: [.glutes], measure: .reps),
        Extra(key: "low-to-high-woodchop", name: "Leñador en polea de abajo hacia arriba", nameEN: "Low-to-high cable woodchop",
              muscle: .core, load: .cable, unilateral: true),
        Extra(key: "half-kneeling-pallof-press", name: "Press Pallof con media rodilla", nameEN: "Half-kneeling Pallof press",
              muscle: .core, load: .cable, unilateral: true),
    ]

    static func coreAndCardioGuide(_ key: String) -> Guide? {
        switch key {
        case "side-plank":
            Guide(detail: "Peso corporal · de lado · por tiempo", focus: "Abdomen, oblicuos",
                  steps: ["Acuéstate de lado con el antebrazo en el piso y el codo bajo el hombro.",
                          "Sube la cadera hasta que el cuerpo quede en línea recta de los pies a la cabeza.",
                          "Aguanta y luego cambia de lado."],
                  mistakes: "Dejar caer la cadera. Girar el torso hacia el piso. Aguantar la respiración.")
        case "hollow-hold":
            Guide(detail: "Peso corporal · boca arriba · por tiempo", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba con los brazos estirados sobre la cabeza.",
                          "Pega la espalda baja al piso y despega hombros y piernas, con las piernas rectas.",
                          "Aguanta en forma de canoa sin que la espalda baja se despegue."],
                  mistakes: "Despegar la espalda baja del piso. Subir mucho las piernas para que sea fácil. Aguantar la respiración.")
        case "cable-crunch":
            Guide(detail: "Polea alta · de rodillas · flexión de tronco", focus: "Abdomen",
                  steps: ["De rodillas frente a la polea alta, toma la cuerda y llévala a los lados de la cabeza.",
                          "Enrolla el torso hacia abajo llevando los codos hacia los muslos, sin mover la cadera.",
                          "Regresa despacio sin soltar la tensión."],
                  mistakes: "Sentarte sobre los talones y jalar con la cadera. Jalar con los brazos. Usar tanto peso que no enrollas la espalda.")
        case "machine-crunch":
            Guide(detail: "Máquina · sentado · flexión de tronco", focus: "Abdomen",
                  steps: ["Ajusta el asiento y toma las manijas o apoya el pecho en la almohadilla.",
                          "Enrolla el torso al frente apretando el abdomen.",
                          "Regresa despacio sin dejar que el peso choque."],
                  mistakes: "Jalar con los brazos. Ir rápido y con rebote. Soltar el peso de golpe.")
        case "decline-crunch":
            Guide(detail: "Peso corporal · banco declinado · flexión de tronco", focus: "Abdomen",
                  steps: ["Acuéstate en el banco declinado con los pies bien sujetos.",
                          "Con las manos en el pecho, sube enrollando el torso hasta despegar la espalda alta.",
                          "Baja despacio sin soltar la tensión."],
                  mistakes: "Jalar la cabeza con las manos. Subir con impulso. Dejarte caer al bajar.")
        case "sit-up":
            Guide(detail: "Peso corporal · en el piso · flexión de tronco completa", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba con las rodillas dobladas y los pies en el piso.",
                          "Sube enrollando el torso hasta quedar sentado, con las manos en el pecho.",
                          "Baja despacio, vértebra por vértebra."],
                  mistakes: "Jalar la cabeza con las manos. Subir con impulso de los brazos. Dejarte caer al bajar.")
        case "bicycle-crunch":
            Guide(detail: "Peso corporal · boca arriba · giro alterno", focus: "Abdomen, oblicuos",
                  steps: ["Acuéstate boca arriba con las manos junto a las sienes y las piernas en el aire, rodillas dobladas.",
                          "Lleva un codo hacia la rodilla contraria mientras estiras la otra pierna.",
                          "Cambia de lado de forma continua y controlada."],
                  mistakes: "Jalar la cabeza con las manos. Mover solo los codos sin girar el torso. Ir tan rápido que pierdes el control.")
        case "reverse-crunch":
            Guide(detail: "Peso corporal · boca arriba · flexión de cadera", focus: "Abdomen, parte baja",
                  steps: ["Acuéstate boca arriba con los brazos a los lados y las rodillas dobladas en el aire.",
                          "Lleva las rodillas hacia el pecho despegando la cadera del piso.",
                          "Baja despacio hasta que la cadera vuelva al piso."],
                  mistakes: "Balancear las piernas con impulso. Empujar con las manos en el piso. Dejar caer las piernas.")
        case "v-up":
            Guide(detail: "Peso corporal · boca arriba · flexión completa", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba con brazos y piernas estirados.",
                          "Sube a la vez torso y piernas rectas hasta tocar los pies con las manos.",
                          "Baja despacio sin dejar caer piernas ni espalda."],
                  mistakes: "Doblar mucho las rodillas. Subir con impulso. Dejarte caer al bajar.")
        case "lying-leg-raise":
            Guide(detail: "Peso corporal · boca arriba · elevación de piernas", focus: "Abdomen, parte baja",
                  steps: ["Acuéstate boca arriba con las piernas estiradas y las manos bajo la cadera o a los lados.",
                          "Sube las piernas rectas hasta que apunten al techo.",
                          "Baja despacio sin que la espalda baja se despegue del piso."],
                  mistakes: "Arquear la espalda baja al bajar. Dejar caer las piernas. Balancearte para subirlas.")
        case "hanging-knee-raise":
            Guide(detail: "Barra fija · colgado · elevación de rodillas", focus: "Abdomen, parte baja",
                  steps: ["Cuélgate de la barra con los brazos extendidos y el cuerpo quieto.",
                          "Sube las rodillas hacia el pecho enrollando un poco la cadera.",
                          "Baja despacio sin balancearte."],
                  mistakes: "Balancearte para subir las rodillas. Bajar de golpe. Subir solo las rodillas sin mover la cadera.")
        case "toes-to-bar":
            Guide(detail: "Barra fija · colgado · elevación completa", focus: "Abdomen",
                  steps: ["Cuélgate de la barra con los brazos extendidos.",
                          "Presiona la barra hacia abajo y sube las piernas hasta que los pies toquen la barra.",
                          "Baja con control hasta colgar recto."],
                  mistakes: "Balancearte sin control. Doblar mucho las rodillas. Dejar caer las piernas de golpe.")
        case "ab-wheel":
            Guide(detail: "Rueda · de rodillas · extensión controlada", focus: "Abdomen",
                  steps: ["De rodillas, toma la rueda con las dos manos bajo los hombros.",
                          "Aprieta abdomen y glúteos y rueda al frente hasta donde puedas sin arquear la espalda.",
                          "Regresa jalando con el abdomen hasta la posición inicial."],
                  mistakes: "Arquear la espalda baja. Llegar más lejos de lo que puedes controlar. Regresar doblando la cadera primero.")
        case "russian-twist":
            Guide(detail: "Peso corporal o disco · sentado · rotación", focus: "Abdomen, oblicuos",
                  steps: ["Siéntate con las rodillas dobladas y el torso un poco atrás, espalda recta.",
                          "Con las manos juntas o un disco, gira el torso hacia un lado.",
                          "Gira al otro lado. Cada lado cuenta como una rep."],
                  mistakes: "Mover solo los brazos sin girar el torso. Redondear la espalda. Ir tan rápido que pierdes el control.")
        case "cable-woodchop":
            Guide(detail: "Polea · de lado · rotación en diagonal", focus: "Abdomen, oblicuos",
                  steps: ["De lado a la polea alta, toma la manija con las dos manos arriba del hombro de ese lado.",
                          "Con los brazos casi rectos, jala en diagonal hacia la cadera contraria girando el torso.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Jalar solo con los brazos. Girar la cadera en vez del torso. Regresar de golpe.")
        case "pallof-press":
            Guide(detail: "Polea · de lado · antirrotación", focus: "Abdomen, oblicuos",
                  steps: ["De lado a la polea a la altura del pecho, toma la manija con las dos manos junto al pecho.",
                          "Aleja un paso de la polea y aprieta el abdomen.",
                          "Empuja la manija al frente sin dejar que el torso gire y regresa al pecho. Termina las reps y cambia de lado."],
                  mistakes: "Dejar que el torso gire hacia la polea. Pararte muy cerca y quitarle tensión. Arquear la espalda.")
        case "dead-bug":
            Guide(detail: "Peso corporal · boca arriba · brazo y pierna contrarios", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba con los brazos al techo y las rodillas dobladas a 90° arriba de la cadera.",
                          "Pega la espalda baja al piso y estira a la vez un brazo atrás y la pierna contraria.",
                          "Regresa al centro y cambia de lado."],
                  mistakes: "Despegar la espalda baja del piso. Ir rápido. Aguantar la respiración.")
        case "bird-dog":
            Guide(detail: "Peso corporal · en cuatro puntos · brazo y pierna contrarios", focus: "Abdomen y espalda baja",
                  steps: ["Ponte en cuatro puntos, manos bajo los hombros y rodillas bajo la cadera.",
                          "Estira un brazo al frente y la pierna contraria atrás hasta que queden en línea con la espalda.",
                          "Aguanta un segundo, regresa y cambia de lado."],
                  mistakes: "Arquear la espalda baja al subir la pierna. Girar la cadera. Ir rápido.")
        case "stomach-vacuum":
            Guide(detail: "Peso corporal · de pie o en cuatro puntos · por tiempo", focus: "Abdomen, transverso",
                  steps: ["De pie o en cuatro puntos, saca todo el aire.",
                          "Sin tomar aire, mete el ombligo hacia la columna lo más que puedas.",
                          "Aguanta unos segundos, suelta y respira normal antes de repetir."],
                  mistakes: "Tomar aire mientras aguantas. Encorvar la espalda. Aguantar hasta marearte.")
        case "side-bend":
            Guide(detail: "Mancuerna · de pie · flexión lateral", focus: "Abdomen, oblicuos",
                  steps: ["De pie con una mancuerna en una mano, a un lado del cuerpo.",
                          "Inclínate hacia el lado de la mancuerna, sin girar ni ir al frente.",
                          "Sube con el oblicuo contrario. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso o inclinarte al frente. Usar una mancuerna en cada mano. Ir rápido y con rebote.")
        case "farmer-walk":
            Guide(detail: "Mancuernas pesadas · caminando · por tiempo", focus: "Agarre, abdomen y trapecio",
                  steps: ["Toma una mancuerna pesada en cada mano y ponte de pie con la espalda recta.",
                          "Camina con pasos cortos, hombros abajo y abdomen firme.",
                          "Al terminar, deja las mancuernas en el piso doblando cadera y rodillas."],
                  mistakes: "Inclinarte a un lado o encorvarte. Subir los hombros hacia las orejas. Levantar o soltar el peso con la espalda redonda.")
        case "elliptical":
            Guide(detail: "Máquina · elíptica · por tiempo", focus: "Cardio",
                  steps: ["Súbete con los pies completos en los pedales y toma las manijas.",
                          "Empieza suave unos minutos para calentar.",
                          "Sube la resistencia o el ritmo según lo que pida tu sesión."],
                  mistakes: "Recargarte en las manijas. Ir de puntas. Encorvar la espalda.")
        case "stair-climber":
            Guide(detail: "Máquina · escaladora · por tiempo", focus: "Cardio y piernas",
                  steps: ["Súbete con la máquina parada y empieza a una velocidad baja.",
                          "Sube cada escalón con el pie completo, erguido.",
                          "Sube la velocidad poco a poco según lo que pida tu sesión."],
                  mistakes: "Recargarte con todo el peso en los barandales. Pisar solo con la punta del pie. Encorvar la espalda.")
        case "battle-ropes":
            Guide(detail: "Cuerdas · de pie · ondas por tiempo", focus: "Cardio y hombros",
                  steps: ["Toma un extremo de cuerda en cada mano, pies al ancho de los hombros y rodillas un poco dobladas.",
                          "Sube y baja los brazos rápido para hacer ondas, alternando o juntos.",
                          "Mantén el abdomen firme y el ritmo constante."],
                  mistakes: "Pararte recto con las rodillas trabadas. Mover solo las muñecas. Encorvar la espalda.")
        case "mountain-climber":
            Guide(detail: "Peso corporal · en plancha · rodillas al pecho", focus: "Cardio y abdomen",
                  steps: ["Ponte en posición de plancha alta, manos bajo los hombros.",
                          "Lleva una rodilla hacia el pecho y regrésala mientras llevas la otra.",
                          "Alterna rápido sin subir ni bajar la cadera."],
                  mistakes: "Subir mucho la cadera. Dejar que los hombros pasen por delante de las manos. Perder la forma por ir rápido.")
        case "jumping-jacks":
            Guide(detail: "Peso corporal · de pie · saltos", focus: "Cardio",
                  steps: ["De pie con los pies juntos y los brazos a los lados.",
                          "Salta abriendo los pies y subiendo los brazos sobre la cabeza.",
                          "Salta de regreso a la posición inicial y sigue a un ritmo constante."],
                  mistakes: "Caer con los talones. Doblar mucho los brazos. Aguantar la respiración.")
        case "oblique-crunch":
            Guide(detail: "Peso corporal · boca arriba · flexión con giro", focus: "Abdomen, oblicuos",
                  steps: ["Acuéstate boca arriba con las rodillas dobladas y cruza un tobillo sobre la rodilla contraria.",
                          "Con la mano contraria junto a la sien, sube girando el torso para llevar el codo hacia esa rodilla.",
                          "Baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Jalar la cabeza con la mano. Mover solo el codo sin girar el torso. Subir con impulso.")
        case "heel-touch":
            Guide(detail: "Peso corporal · boca arriba · inclinación lateral", focus: "Abdomen, oblicuos",
                  steps: ["Acuéstate boca arriba con las rodillas dobladas y los pies en el piso, un poco abiertos.",
                          "Despega los hombros del piso y deja los brazos estirados a los lados.",
                          "Inclínate a un lado hasta tocar el talón y luego al otro, sin bajar los hombros. Cada lado cuenta como una rep."],
                  mistakes: "Bajar los hombros al piso entre reps. Jalar con el cuello. Mover solo los brazos sin doblar el torso de lado.")
        case "flutter-kicks":
            Guide(detail: "Peso corporal · boca arriba · patadas alternas por tiempo", focus: "Abdomen, parte baja",
                  steps: ["Acuéstate boca arriba con las piernas estiradas y las manos bajo la cadera.",
                          "Pega la espalda baja al piso y despega un poco las dos piernas.",
                          "Sube y baja las piernas alternadas, en tramos cortos y sin parar."],
                  mistakes: "Arquear la espalda baja. Doblar mucho las rodillas. Subir tanto las piernas que deja de costar.")
        case "bench-knee-tuck":
            Guide(detail: "Peso corporal · sentado en banco · rodillas al pecho", focus: "Abdomen, parte baja",
                  steps: ["Siéntate en la orilla de un banco plano y agárrate a los lados, detrás de la cadera.",
                          "Inclina el torso un poco atrás y estira las piernas al frente, despegadas del piso.",
                          "Lleva las rodillas al pecho acercando el torso, y vuelve a estirar sin tocar el piso."],
                  mistakes: "Dejarte caer hacia atrás. Apoyar los pies en el piso entre reps. Ir rápido con impulso.")
        case "ball-crunch":
            Guide(detail: "Pelota · boca arriba sobre la pelota · flexión de tronco", focus: "Abdomen",
                  steps: ["Siéntate en la pelota y camina con los pies hasta que la espalda baja quede apoyada en ella.",
                          "Con las manos en el pecho o junto a las sienes, deja que la espalda se arquee un poco sobre la pelota.",
                          "Enrolla el torso hacia arriba apretando el abdomen y baja despacio."],
                  mistakes: "Jalar la cabeza con las manos. Subir hasta quedar sentado (se pierde la tensión). Mover la cadera.")
        case "ball-knee-tuck":
            Guide(detail: "Pelota · en plancha · rodillas al pecho", focus: "Abdomen",
                  steps: ["Ponte en plancha alta con las manos bajo los hombros y las espinillas sobre la pelota.",
                          "Jala las rodillas hacia el pecho rodando la pelota hacia ti.",
                          "Regresa a la plancha estirando las piernas sin dejar caer la cadera."],
                  mistakes: "Dejar caer la cadera al estirar. Dejar que los hombros pasen por delante de las manos. Ir rápido y perder el equilibrio.")
        case "landmine-rotation":
            Guide(detail: "Barra en landmine · de pie · rotación de lado a lado", focus: "Abdomen, oblicuos",
                  steps: ["De pie frente a la landmine, toma la punta de la barra con las dos manos y los brazos casi rectos.",
                          "Gira el torso para llevar la punta en arco hacia una cadera, pivoteando el pie de atrás.",
                          "Regresa por arriba al centro y baja hacia la otra cadera. Cada lado cuenta como una rep."],
                  mistakes: "Mover solo los brazos. Doblar los codos. Usar tanto peso que pierdes el control del arco.")
        case "med-ball-slam":
            Guide(detail: "Balón medicinal · de pie · lanzamiento al piso", focus: "Abdomen, hombros y espalda",
                  steps: ["De pie con los pies al ancho de los hombros, sube el balón sobre la cabeza estirándote.",
                          "Lánzalo con fuerza al piso frente a ti doblando la cadera y apretando el abdomen.",
                          "Recógelo en cuclillas, con la espalda recta, y repite."],
                  mistakes: "Recoger el balón con la espalda redonda. Usar un balón que rebota. Lanzarlo solo con los brazos.")
        case "wall-ball":
            Guide(detail: "Balón medicinal · frente a la pared · sentadilla y lanzamiento", focus: "Piernas, glúteos y hombros",
                  steps: ["De frente a la pared, a un paso, sostén el balón frente al pecho con las dos manos.",
                          "Baja en sentadilla y al subir lanza el balón hacia un punto alto de la pared.",
                          "Atrápalo al bajar y entra directo a la siguiente sentadilla."],
                  mistakes: "No bajar completo en la sentadilla. Lanzar solo con los brazos. Pararte tan lejos que el balón no regresa a ti.")
        case "recumbent-bike":
            Guide(detail: "Máquina · bicicleta reclinada · por tiempo", focus: "Cardio",
                  steps: ["Ajusta el asiento: con el pedal más lejos, la rodilla queda un poco doblada.",
                          "Recarga la espalda en el respaldo y empieza suave unos minutos para calentar.",
                          "Sube la resistencia o el ritmo según lo que pida tu sesión."],
                  mistakes: "Poner el asiento tan lejos que estiras la rodilla por completo. Despegar la espalda del respaldo. Ir de puntas.")
        case "plank-shoulder-tap":
            Guide(detail: "Peso corporal · plancha alta · un lado y otro", focus: "Abdomen, hombros",
                  steps: ["En plancha alta, con las manos bajo los hombros y los pies un poco abiertos.",
                          "Despega una mano y toca el hombro contrario sin que la cadera se mueva.",
                          "Regresa la mano al piso y cambia de lado. Cada toque cuenta como una rep."],
                  mistakes: "Mecer la cadera de lado a lado. Juntar los pies, que hace todo más inestable. Ir tan rápido que el cuerpo se tuerce.")
        case "plank-up-down":
            Guide(detail: "Peso corporal · de antebrazos a manos", focus: "Abdomen, hombros y tríceps",
                  steps: ["Empieza en plancha sobre los antebrazos, con el cuerpo en línea recta.",
                          "Apoya una mano y luego la otra hasta quedar en plancha alta.",
                          "Baja un antebrazo y luego el otro. Alterna con qué brazo empiezas."],
                  mistakes: "Subir la cadera al cambiar de posición. Dejar que la espalda baja se hunda. Mover la cadera de lado a lado.")
        case "weighted-plank":
            Guide(detail: "Disco · en la espalda · por tiempo", focus: "Abdomen",
                  steps: ["Ponte en plancha sobre los antebrazos, con los codos bajo los hombros.",
                          "Que un compañero te ponga el disco sobre la espalda alta, no sobre la espalda baja.",
                          "Aprieta el abdomen y los glúteos y aguanta el tiempo de la serie."],
                  mistakes: "Poner el disco sobre la cadera o la espalda baja. Dejar que la cadera se hunda con el peso. Aguantar la respiración.")
        case "weighted-crunch":
            Guide(detail: "Disco · en el piso · contra el pecho", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba con las rodillas dobladas y abraza un disco contra el pecho.",
                          "Despega los hombros del piso enrollando el tronco y apretando el abdomen.",
                          "Baja despacio sin dejar caer la cabeza."],
                  mistakes: "Jalar con el cuello. Subir con impulso. Usar tanto peso que el disco se va hacia la cara.")
        case "windshield-wipers":
            Guide(detail: "Peso corporal · acostado · piernas de lado a lado", focus: "Oblicuos, abdomen",
                  steps: ["Acostado boca arriba, abre los brazos en el piso y sube las piernas juntas hacia el techo.",
                          "Baja las piernas hacia un lado, sin despegar los hombros, hasta donde las controles.",
                          "Regresa al centro y baja hacia el otro lado. Cada lado cuenta como una rep."],
                  mistakes: "Dejar caer las piernas sin control. Despegar el hombro contrario. Abrir las piernas.")
        case "toe-touch":
            Guide(detail: "Peso corporal · acostado · piernas arriba", focus: "Abdomen",
                  steps: ["Acostado boca arriba, sube las piernas estiradas hacia el techo y los brazos también.",
                          "Despega los hombros y lleva las manos hacia las puntas de los pies.",
                          "Baja los hombros despacio sin bajar las piernas."],
                  mistakes: "Jalar la cabeza con el cuello. Mecer las piernas para alcanzar. Doblar mucho las rodillas.")
        case "torso-rotation-machine":
            Guide(detail: "Máquina · sentado · giro del tronco", focus: "Oblicuos",
                  steps: ["Siéntate con las piernas fijas en los cojines y el pecho contra el respaldo de enfrente.",
                          "Gira el tronco hacia un lado con el abdomen, no con los brazos.",
                          "Regresa despacio al centro. Haz todas las reps de un lado y luego cambia el ajuste al otro."],
                  mistakes: "Girar de golpe. Usar tanto peso que la espalda baja se tuerce de más. Jalar con los brazos.")
        case "hanging-oblique-knee-raise":
            Guide(detail: "Peso corporal · colgado · rodillas hacia un lado", focus: "Oblicuos, abdomen",
                  steps: ["Cuélgate de la barra con los brazos estirados y el cuerpo quieto.",
                          "Sube las rodillas dobladas hacia un costado, girando un poco la cadera.",
                          "Baja con control y sube hacia el otro lado. Cada lado cuenta como una rep."],
                  mistakes: "Columpiarse para subir. Bajar las piernas de golpe. Subir las rodillas solo al frente.")
        case "suitcase-carry":
            Guide(detail: "Mancuerna · una mano · caminando", focus: "Oblicuos, abdomen y agarre",
                  steps: ["Toma una mancuerna pesada con una mano, como si cargaras una maleta.",
                          "Camina derecho, sin inclinarte hacia el lado del peso, con los hombros parejos.",
                          "Al terminar el tiempo, cambia de mano."],
                  mistakes: "Inclinarse hacia la mancuerna o hacia el otro lado. Subir el hombro del lado del peso. Dar pasos cortos y torcidos.")
        case "kb-windmill":
            Guide(detail: "Pesa rusa · de pie · brazo arriba", focus: "Oblicuos, hombro y cadera",
                  steps: ["De pie con los pies un poco más abiertos que la cadera, sube la pesa sobre la cabeza con el brazo estirado.",
                          "Sin dejar de mirar la pesa, empuja la cadera hacia el lado del brazo de arriba y baja la otra mano por la pierna.",
                          "Sube despacio a la posición de inicio. Haz todas las reps y cambia de lado."],
                  mistakes: "Doblar el brazo de la pesa. Redondear la espalda para bajar más. Dejar de ver la pesa.")
        case "barbell-thruster":
            Guide(detail: "Barra · sentadilla frontal y press", focus: "Piernas, glúteos y hombros",
                  steps: ["Con la barra apoyada al frente de los hombros y los codos altos, baja en sentadilla frontal.",
                          "Sube con fuerza y usa ese impulso para empujar la barra sobre la cabeza.",
                          "Baja la barra a los hombros y entra directo a la siguiente sentadilla."],
                  mistakes: "Bajar los codos en la sentadilla. Hacer el press solo con los brazos, separado de las piernas. Arquear la espalda baja arriba.")
        case "sled-pull":
            Guide(detail: "Trineo · con correas · caminando hacia atrás", focus: "Piernas, espalda y agarre",
                  steps: ["De frente al trineo, toma las correas con los brazos estirados y baja un poco la cadera.",
                          "Camina hacia atrás con pasos cortos, empujando el piso con los talones.",
                          "Mantén el pecho arriba y la tensión en las correas hasta terminar el tramo."],
                  mistakes: "Jalar con los brazos doblados. Redondear la espalda. Dar pasos largos que te desequilibran.")
        case "bear-crawl":
            Guide(detail: "Peso corporal · en cuatro apoyos · avanzando", focus: "Abdomen, hombros y piernas",
                  steps: ["En cuatro apoyos, despega las rodillas un palmo del piso con la espalda plana.",
                          "Avanza moviendo la mano y el pie contrarios al mismo tiempo, con pasos cortos.",
                          "Mantén la cadera baja y quieta durante todo el tiempo."],
                  mistakes: "Subir la cadera muy alto. Apoyar las rodillas. Dar pasos tan largos que la espalda se mueve.")
        case "ski-erg":
            Guide(detail: "Máquina · de pie · jalando los mangos", focus: "Cardio, espalda y brazos",
                  steps: ["De pie frente a la máquina, toma los mangos arriba con los brazos casi estirados.",
                          "Jala hacia abajo doblando la cadera y un poco las rodillas, hasta que las manos pasen los muslos.",
                          "Sube despacio a estirarte y repite con ritmo."],
                  mistakes: "Jalar solo con los brazos. Hacer sentadilla en lugar de doblar la cadera. Redondear la espalda abajo.")
        case "high-knees":
            Guide(detail: "Peso corporal · en el lugar · por tiempo", focus: "Cardio",
                  steps: ["De pie, corre en el lugar subiendo cada rodilla a la altura de la cadera.",
                          "Cae en la punta de los pies y mueve los brazos al ritmo de las piernas.",
                          "Mantén el tronco derecho y el ritmo hasta terminar el tiempo."],
                  mistakes: "Echarse para atrás. Subir poco las rodillas. Caer con los talones de golpe.")
        case "butt-kicks":
            Guide(detail: "Peso corporal · en el lugar · por tiempo", focus: "Cardio, femorales",
                  steps: ["De pie, corre en el lugar llevando cada talón hacia el glúteo.",
                          "Deja las rodillas apuntando al piso y mueve los brazos al ritmo.",
                          "Cae suave en la punta de los pies hasta terminar el tiempo."],
                  mistakes: "Inclinarse al frente. Llevar las rodillas hacia adelante. Caer con los talones.")
        case "skater-jump":
            Guide(detail: "Peso corporal · saltos de lado a lado", focus: "Cardio, piernas y glúteos",
                  steps: ["Párate en una pierna con la rodilla un poco doblada y el tronco al frente.",
                          "Salta de lado y cae en la otra pierna, con la de atrás cruzada detrás.",
                          "Amortigua la caída doblando la rodilla y salta de regreso."],
                  mistakes: "Caer con la rodilla recta. Dejar que la rodilla se vaya hacia adentro. Saltar tan lejos que pierdes el equilibrio.")
        case "boxing-bag":
            Guide(detail: "Costal · en guardia · por rounds", focus: "Cardio, hombros y abdomen",
                  steps: ["Ponte vendas o guantes y párate en guardia, con un pie adelante y las manos cerca de la cara.",
                          "Golpea el costal girando la cadera y el pie de atrás, no solo con el brazo.",
                          "Regresa la mano a la guardia después de cada golpe y muévete alrededor del costal."],
                  mistakes: "Golpear sin vendas ni guantes. Bajar la guardia. Estirar el codo por completo de golpe.")
        case "hiking":
            Guide(detail: "Afuera · en sendero · por tiempo", focus: "Cardio, piernas",
                  steps: ["Usa calzado con buen agarre y lleva agua.",
                          "En las subidas da pasos cortos e inclina un poco el tronco al frente.",
                          "En las bajadas dobla un poco las rodillas y ve más despacio."],
                  mistakes: "Dar zancadas largas en las subidas. Bajar con las rodillas rectas. Salir sin agua.")
        case "high-plank":
            Guide(detail: "Peso corporal · sobre las manos · por tiempo", focus: "Abdomen, hombros",
                  steps: ["Apoya las manos bajo los hombros con los brazos estirados y las puntas de los pies en el piso.",
                          "Aprieta abdomen y glúteos para que el cuerpo quede en línea recta de la cabeza a los talones.",
                          "Empuja el piso para separar un poco los omóplatos y aguanta."],
                  mistakes: "Dejar caer la cadera. Subir la cadera en pico. Hundir el pecho entre los hombros.")
        case "side-plank-hip-dip":
            Guide(detail: "Peso corporal · de lado · bajar y subir la cadera", focus: "Oblicuos",
                  steps: ["Ponte en plancha lateral con el antebrazo en el piso, el codo bajo el hombro y los pies uno sobre otro.",
                          "Baja la cadera hasta casi tocar el piso sin girar el torso.",
                          "Súbela apretando el costado hasta pasar la línea recta. Termina las repeticiones y cambia de lado."],
                  mistakes: "Descansar la cadera en el piso. Girar el pecho hacia el piso. Hundir el hombro de apoyo.")
        case "legs-up-crunch":
            Guide(detail: "Peso corporal · piernas arriba a 90° · encogimiento", focus: "Abdomen",
                  steps: ["Acuéstate boca arriba y sube las piernas con las rodillas dobladas a 90°, o apoya las pantorrillas en un banco.",
                          "Pon las manos detrás de la cabeza sin jalar el cuello.",
                          "Despega los hombros del piso acercando las costillas a la cadera y baja despacio."],
                  mistakes: "Jalar la cabeza con las manos. Mover las piernas para impulsarte. Subir con la espalda baja en lugar de enrollarte.")
        case "standing-cable-crunch":
            Guide(detail: "Polea alta · de pie, de espaldas a la torre · encogimiento", focus: "Abdomen",
                  steps: ["Pon la cuerda en la polea alta, sujétala junto a la cabeza y párate de espaldas a la torre.",
                          "Con las rodillas un poco dobladas, enrolla el torso hacia abajo llevando los codos a los muslos.",
                          "Regresa despacio sin dejar que el peso te jale hacia atrás."],
                  mistakes: "Doblarte desde la cadera en lugar de enrollar la columna. Jalar con los brazos. Dejar que la pila choque.")
        case "plank-leg-raise":
            Guide(detail: "Peso corporal · plancha en antebrazos · una pierna arriba", focus: "Abdomen, glúteos",
                  steps: ["Ponte en plancha sobre los antebrazos con el cuerpo en línea recta.",
                          "Sube una pierna estirada unos centímetros, aprieta el glúteo y bájala.",
                          "Alterna las piernas sin que la cadera se mueva."],
                  mistakes: "Girar la cadera al subir la pierna. Subir la pierna tan alto que se arquea la espalda. Dejar caer la cadera.")
        case "low-to-high-woodchop":
            Guide(detail: "Polea baja · de la rodilla al hombro contrario · giro", focus: "Oblicuos",
                  steps: ["Pon el estribo en la polea baja y párate de lado a la torre, con los pies al ancho de los hombros.",
                          "Toma el estribo con las dos manos junto a la rodilla de cerca, con los brazos casi estirados.",
                          "Gira el torso y sube las manos en diagonal hasta arriba del hombro contrario, girando el pie de atrás.",
                          "Regresa despacio y cambia de lado al terminar."],
                  mistakes: "Jalar solo con los brazos. Arquear la espalda baja arriba. Ir rápido y con impulso.")
        case "half-kneeling-pallof-press":
            Guide(detail: "Polea · con una rodilla en el piso · sin girar", focus: "Abdomen, oblicuos",
                  steps: ["Pon la polea a la altura del pecho y arrodíllate de lado a la torre, con la rodilla de cerca en el piso.",
                          "Sujeta el estribo con las dos manos contra el pecho y aprieta el glúteo de la pierna de abajo.",
                          "Estira los brazos al frente sin dejar que el torso gire hacia la polea, aguanta un segundo y regresa.",
                          "Termina las repeticiones y cambia de lado."],
                  mistakes: "Dejar que la cadera se mueva hacia atrás. Girar hacia la polea. Arquear la espalda baja.")
        default:
            nil
        }
    }
}
