import Foundation
import CenitDesign

// La biblioteca ampliada: pierna y glúteo (102 ejercicios; 12 de Free Exercise DB, 25 de la tanda 13 y 23 variantes de agarre y postura de la tanda 16 desde el 6 dic 2026). Ver `LibraryCatalog.more`.
extension LibraryCatalog {
    static let legs: [Extra] = [
        Extra(key: "front-squat", name: "Sentadilla frontal", nameEN: "Front squat", muscle: .legs, load: .barbell,
              secondary: [.glutes, .core]),
        Extra(key: "smith-squat", name: "Sentadilla en Smith", nameEN: "Smith machine squat", muscle: .legs, load: .machine,
              secondary: [.glutes], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "box-squat", name: "Sentadilla al cajón", nameEN: "Box squat", muscle: .legs, load: .barbell,
              secondary: [.glutes]),
        Extra(key: "pendulum-squat", name: "Sentadilla péndulo", nameEN: "Pendulum squat", muscle: .legs, load: .machine,
              secondary: [.glutes]),
        Extra(key: "sissy-squat", name: "Sentadilla sissy", nameEN: "Sissy squat", muscle: .legs, load: .bodyweight,
              measure: .reps),
        Extra(key: "split-squat", name: "Sentadilla dividida", nameEN: "Split squat", muscle: .legs, load: .dumbbells,
              secondary: [.glutes], unilateral: true),
        Extra(key: "sumo-squat", name: "Sentadilla sumo con mancuerna", nameEN: "Dumbbell sumo squat", muscle: .legs,
              load: .dumbbells, secondary: [.glutes]),
        Extra(key: "jump-squat", name: "Sentadilla con salto", nameEN: "Jump squat", muscle: .legs, load: .bodyweight,
              secondary: [.glutes], measure: .reps),
        Extra(key: "wall-sit", name: "Sentadilla en pared", nameEN: "Wall sit", muscle: .legs, load: .bodyweight, measure: .time),
        Extra(key: "single-leg-press", name: "Prensa a una pierna", nameEN: "Single-leg press", muscle: .legs, load: .machine,
              secondary: [.glutes], unilateral: true),
        Extra(key: "leg-extension", name: "Extensión de pierna", nameEN: "Leg extension", muscle: .legs, load: .machine),
        Extra(key: "standing-leg-curl", name: "Curl femoral de pie", nameEN: "Standing leg curl", muscle: .legs, load: .machine,
              unilateral: true),
        Extra(key: "nordic-curl", name: "Curl nórdico", nameEN: "Nordic hamstring curl", muscle: .legs, load: .bodyweight,
              measure: .reps),
        Extra(key: "sumo-deadlift", name: "Peso muerto sumo", nameEN: "Sumo deadlift", muscle: .legs, load: .barbell,
              secondary: [.glutes, .back]),
        Extra(key: "stiff-leg-deadlift", name: "Peso muerto piernas rígidas", nameEN: "Stiff-leg deadlift", muscle: .legs,
              load: .barbell, secondary: [.glutes, .back]),
        Extra(key: "db-romanian-deadlift", name: "Peso muerto rumano con mancuernas", nameEN: "Dumbbell Romanian deadlift",
              muscle: .legs, load: .dumbbells, secondary: [.glutes, .back]),
        Extra(key: "single-leg-rdl", name: "Peso muerto a una pierna", nameEN: "Single-leg Romanian deadlift", muscle: .legs,
              load: .dumbbells, secondary: [.glutes, .back], unilateral: true),
        Extra(key: "trap-bar-deadlift", name: "Peso muerto con barra hexagonal", nameEN: "Trap bar deadlift", muscle: .legs,
              load: .barbell, secondary: [.glutes, .back], equipment: "Barra hexagonal", equipmentEN: "Trap bar"),
        Extra(key: "good-morning", name: "Buenos días", nameEN: "Good morning", muscle: .legs, load: .barbell,
              secondary: [.back, .glutes]),
        Extra(key: "walking-lunge", name: "Zancadas caminando", nameEN: "Walking lunges", muscle: .legs, load: .dumbbells,
              secondary: [.glutes], unilateral: true),
        Extra(key: "reverse-lunge", name: "Zancadas hacia atrás", nameEN: "Reverse lunges", muscle: .legs, load: .dumbbells,
              secondary: [.glutes], unilateral: true),
        Extra(key: "barbell-lunge", name: "Zancadas con barra", nameEN: "Barbell lunge", muscle: .legs, load: .barbell,
              secondary: [.glutes], unilateral: true),
        Extra(key: "lateral-lunge", name: "Zancadas laterales", nameEN: "Lateral lunges", muscle: .legs, load: .dumbbells,
              secondary: [.glutes], unilateral: true),
        Extra(key: "curtsy-lunge", name: "Zancada cruzada", nameEN: "Curtsy lunge", muscle: .legs, load: .dumbbells,
              secondary: [.glutes], unilateral: true),
        Extra(key: "step-up", name: "Subidas al cajón", nameEN: "Step-ups", muscle: .legs, load: .dumbbells,
              secondary: [.glutes], unilateral: true),
        Extra(key: "hip-adduction", name: "Aductor en máquina", nameEN: "Hip adduction machine", muscle: .legs, load: .machine),
        Extra(key: "seated-calf-raise", name: "Pantorrilla sentado", nameEN: "Seated calf raise", muscle: .legs, load: .machine),
        Extra(key: "leg-press-calf-raise", name: "Pantorrilla en prensa", nameEN: "Leg press calf raise", muscle: .legs,
              load: .machine),
        Extra(key: "single-leg-calf-raise", name: "Pantorrilla a una pierna", nameEN: "Single-leg calf raise", muscle: .legs,
              load: .dumbbells, unilateral: true),
        Extra(key: "box-jump", name: "Saltos al cajón", nameEN: "Box jumps", muscle: .legs, load: .bodyweight,
              secondary: [.glutes], measure: .reps),
        Extra(key: "sled-push", name: "Empuje de trineo", nameEN: "Sled push", muscle: .legs, load: .machine,
              secondary: [.glutes], measure: .weightAndTime, equipment: "Trineo", equipmentEN: "Sled"),
        Extra(key: "power-clean", name: "Cargada de potencia", nameEN: "Power clean", muscle: .legs, load: .barbell,
              secondary: [.back, .shoulders, .glutes]),
        Extra(key: "db-thruster", name: "Thruster con mancuernas", nameEN: "Dumbbell thruster", muscle: .legs, load: .dumbbells,
              secondary: [.shoulders, .glutes]),
        Extra(key: "glute-bridge", name: "Puente de glúteo", nameEN: "Glute bridge", muscle: .glutes, load: .bodyweight,
              secondary: [.legs]),
        Extra(key: "single-leg-hip-thrust", name: "Hip thrust a una pierna", nameEN: "Single-leg hip thrust", muscle: .glutes,
              load: .bodyweight, secondary: [.legs], measure: .reps, unilateral: true),
        Extra(key: "machine-hip-thrust", name: "Hip thrust en máquina", nameEN: "Machine hip thrust", muscle: .glutes,
              load: .machine, secondary: [.legs]),
        Extra(key: "hip-abduction", name: "Abductor en máquina", nameEN: "Hip abduction machine", muscle: .glutes,
              load: .machine),
        Extra(key: "cable-hip-abduction", name: "Abducción en polea", nameEN: "Cable hip abduction", muscle: .glutes,
              load: .cable, unilateral: true),
        Extra(key: "cable-kickback", name: "Patada de glúteo en polea", nameEN: "Cable glute kickback", muscle: .glutes,
              load: .cable, secondary: [.legs], unilateral: true),
        Extra(key: "machine-glute-kickback", name: "Patada de glúteo en máquina", nameEN: "Machine glute kickback",
              muscle: .glutes, load: .machine, secondary: [.legs], unilateral: true),
        Extra(key: "cable-pull-through", name: "Pull through en polea", nameEN: "Cable pull-through", muscle: .glutes,
              load: .cable, secondary: [.legs]),
        Extra(key: "kettlebell-swing", name: "Swing con pesa rusa", nameEN: "Kettlebell swing", muscle: .glutes,
              load: .dumbbells, secondary: [.legs, .back], equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        // Free Exercise DB: pierna y glúteo.
        Extra(key: "smith-rdl", name: "Peso muerto rumano en Smith", nameEN: "Smith machine Romanian deadlift", muscle: .legs,
              load: .machine, secondary: [.glutes, .back], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "smith-bulgarian-split-squat", name: "Zancadas búlgaras en Smith", nameEN: "Smith machine Bulgarian split squats",
              muscle: .legs, load: .machine, secondary: [.glutes], unilateral: true, equipment: "Smith",
              equipmentEN: "Smith machine"),
        Extra(key: "smith-hip-thrust", name: "Hip thrust en Smith", nameEN: "Smith machine hip thrust", muscle: .glutes,
              load: .machine, secondary: [.legs], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "smith-calf-raise", name: "Pantorrilla en Smith", nameEN: "Smith machine calf raise", muscle: .legs,
              load: .machine, equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "donkey-calf-raise", name: "Pantorrilla tipo burro", nameEN: "Donkey calf raise", muscle: .legs,
              load: .machine),
        Extra(key: "belt-squat", name: "Sentadilla con cinturón", nameEN: "Belt squat", muscle: .legs, load: .machine,
              secondary: [.glutes]),
        Extra(key: "pistol-squat", name: "Sentadilla pistola", nameEN: "Pistol squat", muscle: .legs, load: .bodyweight,
              secondary: [.glutes, .core], measure: .reps, unilateral: true),
        Extra(key: "glute-ham-raise", name: "Elevación glúteo-femoral en GHD", nameEN: "Glute-ham raise", muscle: .legs, load: .bodyweight,
              secondary: [.glutes], measure: .reps, equipment: "GHD", equipmentEN: "GHD"),
        Extra(key: "reverse-hyperextension", name: "Hiperextensión inversa", nameEN: "Reverse hyperextension", muscle: .glutes,
              load: .machine, secondary: [.legs, .back]),
        Extra(key: "cable-hip-adduction", name: "Aducción en polea", nameEN: "Cable hip adduction", muscle: .legs,
              load: .cable, unilateral: true),
        Extra(key: "quadruped-glute-kickback", name: "Patada de glúteo en cuatro puntos", nameEN: "Quadruped glute kickback",
              muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .reps, unilateral: true),
        Extra(key: "band-lateral-walk", name: "Caminata lateral con banda", nameEN: "Band lateral walk", muscle: .glutes,
              load: .bodyweight, measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        // Tanda 13: pierna y glúteo en cada equipo del gimnasio
        Extra(key: "pause-squat", name: "Sentadilla con pausa", nameEN: "Pause squat",
              muscle: .legs, load: .barbell, secondary: [.glutes]),
        Extra(key: "smith-front-squat", name: "Sentadilla frontal en Smith", nameEN: "Smith machine front squat",
              muscle: .legs, load: .machine, secondary: [.glutes], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "landmine-squat", name: "Sentadilla landmine", nameEN: "Landmine squat",
              muscle: .legs, load: .barbell, secondary: [.glutes], equipment: "Landmine", equipmentEN: "Landmine"),
        Extra(key: "kb-goblet-squat", name: "Sentadilla con copa con pesa rusa", nameEN: "Kettlebell goblet squat",
              muscle: .legs, load: .dumbbells, secondary: [.glutes], equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "kb-sumo-squat", name: "Sentadilla sumo con pesa rusa", nameEN: "Kettlebell sumo squat",
              muscle: .legs, load: .dumbbells, secondary: [.glutes], equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "cossack-squat", name: "Sentadilla cosaca", nameEN: "Cossack squat",
              muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .reps),
        Extra(key: "reverse-hack-squat", name: "Sentadilla hack invertida", nameEN: "Reverse hack squat",
              muscle: .glutes, load: .machine, secondary: [.legs]),
        Extra(key: "horizontal-leg-press", name: "Prensa horizontal", nameEN: "Horizontal leg press",
              muscle: .legs, load: .machine, secondary: [.glutes]),
        Extra(key: "single-leg-extension", name: "Extensión de pierna a una pierna", nameEN: "Single-leg extension",
              muscle: .legs, load: .machine, unilateral: true),
        Extra(key: "smith-lunge", name: "Sentadilla dividida en Smith", nameEN: "Smith machine split squat",
              muscle: .legs, load: .machine, secondary: [.glutes], unilateral: true, equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "jumping-lunge", name: "Zancadas con salto", nameEN: "Jumping lunges",
              muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .reps),
        Extra(key: "broad-jump", name: "Salto de longitud", nameEN: "Broad jump",
              muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .reps),
        Extra(key: "ball-leg-curl", name: "Curl femoral en pelota", nameEN: "Stability ball leg curl",
              muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .reps, equipment: "Pelota", equipmentEN: "Stability ball"),
        Extra(key: "kb-rdl", name: "Peso muerto rumano con pesa rusa", nameEN: "Kettlebell Romanian deadlift",
              muscle: .legs, load: .dumbbells, secondary: [.glutes, .back], equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "db-hip-thrust", name: "Hip thrust con mancuerna", nameEN: "Dumbbell hip thrust",
              muscle: .glutes, load: .dumbbells, secondary: [.legs]),
        Extra(key: "band-glute-kickback", name: "Patada de glúteo con banda", nameEN: "Band glute kickback",
              muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .reps, unilateral: true, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "fire-hydrant", name: "Patada lateral en cuatro puntos", nameEN: "Fire hydrant",
              muscle: .glutes, load: .bodyweight, measure: .reps, unilateral: true),
        Extra(key: "band-hip-abduction", name: "Abducción con banda sentado", nameEN: "Seated band hip abduction",
              muscle: .glutes, load: .bodyweight, measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "clamshell", name: "Almeja con banda", nameEN: "Band clamshell",
              muscle: .glutes, load: .bodyweight, measure: .reps, unilateral: true, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "side-lying-leg-raise", name: "Elevación lateral de pierna acostado", nameEN: "Side-lying leg raise",
              muscle: .glutes, load: .bodyweight, measure: .reps, unilateral: true),
        Extra(key: "copenhagen-plank", name: "Plancha Copenhague", nameEN: "Copenhagen plank",
              muscle: .legs, load: .bodyweight, secondary: [.core], measure: .time, unilateral: true, equipment: "Banco", equipmentEN: "Bench"),
        Extra(key: "db-calf-raise", name: "Pantorrilla con mancuernas", nameEN: "Dumbbell calf raise",
              muscle: .legs, load: .dumbbells),
        Extra(key: "barbell-calf-raise", name: "Pantorrilla con barra", nameEN: "Barbell calf raise",
              muscle: .legs, load: .barbell),
        Extra(key: "bodyweight-calf-raise", name: "Pantorrilla sin peso", nameEN: "Bodyweight calf raise",
              muscle: .legs, load: .bodyweight, measure: .reps),
        Extra(key: "tibialis-raise", name: "Elevación de tibial", nameEN: "Tibialis raise",
              muscle: .legs, load: .bodyweight, measure: .reps),
        // Tanda 16: variantes de agarre y postura
        Extra(key: "low-bar-squat", name: "Sentadilla con barra baja", nameEN: "Low-bar squat",
              muscle: .legs, load: .barbell, secondary: [.glutes, .back]),
        Extra(key: "heel-elevated-goblet-squat", name: "Sentadilla con copa con talones elevados", nameEN: "Heels-elevated goblet squat",
              muscle: .legs, load: .dumbbells, secondary: [.glutes]),
        Extra(key: "leg-press-high-feet", name: "Prensa con pies altos", nameEN: "Leg press (high feet)",
              muscle: .glutes, load: .machine, secondary: [.legs]),
        Extra(key: "leg-press-low-feet", name: "Prensa con pies bajos", nameEN: "Leg press (low feet)",
              muscle: .legs, load: .machine, secondary: [.glutes]),
        Extra(key: "leg-press-wide-stance", name: "Prensa con pies abiertos", nameEN: "Wide-stance leg press",
              muscle: .legs, load: .machine, secondary: [.glutes]),
        Extra(key: "wide-stance-squat", name: "Sentadilla sumo con barra", nameEN: "Wide-stance barbell squat",
              muscle: .legs, load: .barbell, secondary: [.glutes]),
        Extra(key: "smith-squat-feet-forward", name: "Sentadilla en Smith con pies adelantados", nameEN: "Smith machine squat (feet forward)",
              muscle: .legs, load: .machine, secondary: [.glutes], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "deficit-deadlift", name: "Peso muerto con déficit", nameEN: "Deficit deadlift",
              muscle: .back, load: .barbell, secondary: [.legs, .glutes]),
        Extra(key: "pause-deadlift", name: "Peso muerto con pausa", nameEN: "Pause deadlift",
              muscle: .back, load: .barbell, secondary: [.legs, .glutes]),
        Extra(key: "deficit-sumo-squat", name: "Sentadilla sumo con déficit", nameEN: "Deficit dumbbell sumo squat",
              muscle: .legs, load: .dumbbells, secondary: [.glutes]),
        Extra(key: "front-foot-elevated-split-squat", name: "Sentadilla dividida con pie delantero elevado", nameEN: "Front-foot-elevated split squat",
              muscle: .legs, load: .dumbbells, secondary: [.glutes], unilateral: true),
        Extra(key: "deficit-reverse-lunge", name: "Zancadas hacia atrás con déficit", nameEN: "Deficit reverse lunges",
              muscle: .legs, load: .dumbbells, secondary: [.glutes], unilateral: true),
        Extra(key: "lateral-step-up", name: "Subida lateral al cajón", nameEN: "Lateral step-up",
              muscle: .legs, load: .dumbbells, secondary: [.glutes], unilateral: true),
        Extra(key: "single-leg-lying-leg-curl", name: "Curl femoral acostado a una pierna", nameEN: "Single-leg lying leg curl",
              muscle: .legs, load: .machine, unilateral: true),
        Extra(key: "single-leg-seated-leg-curl", name: "Curl femoral sentado a una pierna", nameEN: "Single-leg seated leg curl",
              muscle: .legs, load: .machine, unilateral: true),
        Extra(key: "pause-hip-thrust", name: "Hip thrust con pausa", nameEN: "Pause hip thrust",
              muscle: .glutes, load: .barbell, secondary: [.legs]),
        Extra(key: "frog-pump", name: "Frog pumps", nameEN: "Frog pumps",
              muscle: .glutes, load: .bodyweight, measure: .reps),
        Extra(key: "b-stance-hip-thrust", name: "Hip thrust en B", nameEN: "B-stance hip thrust",
              muscle: .glutes, load: .barbell, secondary: [.legs], unilateral: true),
        Extra(key: "b-stance-rdl", name: "Peso muerto rumano en B", nameEN: "B-stance Romanian deadlift",
              muscle: .legs, load: .dumbbells, secondary: [.glutes, .back], unilateral: true),
        Extra(key: "lean-forward-hip-abduction", name: "Abductor en máquina inclinado al frente", nameEN: "Hip abduction machine (leaning forward)",
              muscle: .glutes, load: .machine),
        Extra(key: "glute-back-extension", name: "Hiperextensiones para glúteo", nameEN: "Glute-focused back extension",
              muscle: .glutes, load: .bodyweight, secondary: [.legs, .back]),
        Extra(key: "single-leg-box-squat", name: "Sentadilla a una pierna al banco", nameEN: "Single-leg box squat",
              muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .reps, unilateral: true, equipment: "Banco", equipmentEN: "Bench"),
        Extra(key: "feet-elevated-glute-bridge", name: "Puente de glúteo con pies elevados", nameEN: "Feet-elevated glute bridge",
              muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .reps),
    ]

    static func legsGuide(_ key: String) -> Guide? {
        switch key {
        case "front-squat":
            Guide(detail: "Barra · al frente de los hombros · sentadilla", focus: "Piernas, cuádriceps",
                  steps: ["Barra sobre la parte de adelante de los hombros, codos altos y al frente.",
                          "Pies al ancho de los hombros. Toma aire y aprieta el abdomen.",
                          "Baja con el torso lo más vertical posible hasta que la cadera pase las rodillas.",
                          "Empuja el piso con todo el pie para subir, sin bajar los codos."],
                  mistakes: "Dejar caer los codos y que la barra ruede al frente. Levantar los talones. Dejar que las rodillas se vayan hacia adentro.")
        case "smith-squat":
            Guide(detail: "Máquina Smith · barra en la espalda · sentadilla guiada", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Barra sobre la parte alta de la espalda, pies un poco adelante de la línea de la barra.",
                          "Gira la barra para soltarla y aprieta el abdomen.",
                          "Baja doblando cadera y rodillas hasta que los muslos queden paralelos al piso.",
                          "Empuja con todo el pie para subir."],
                  mistakes: "Poner los pies justo bajo la barra. Levantar los talones. Bajar solo un cuarto del recorrido.")
        case "box-squat":
            Guide(detail: "Barra · sentándote en un cajón · sentadilla", focus: "Piernas, glúteos y femorales",
                  steps: ["Pon un cajón detrás de ti a la altura de las rodillas. Barra sobre la parte alta de la espalda.",
                          "Lleva la cadera atrás y baja hasta sentarte suave en el cajón.",
                          "Sin relajarte, empuja el piso para subir."],
                  mistakes: "Dejarte caer sobre el cajón. Relajar el abdomen al sentarte. Rebotar para subir.")
        case "pendulum-squat":
            Guide(detail: "Máquina · péndulo · sentadilla guiada", focus: "Piernas, cuádriceps",
                  steps: ["Espalda contra el respaldo, hombros bajo las almohadillas y pies al centro de la plataforma.",
                          "Quita el seguro y baja doblando las rodillas lo más que puedas sin despegar la espalda.",
                          "Empuja con todo el pie para subir, sin trabar las rodillas."],
                  mistakes: "Despegar la espalda del respaldo. Levantar los talones. Bajar a medias.")
        case "sissy-squat":
            Guide(detail: "Peso corporal · rodillas al frente · sentadilla", focus: "Piernas, cuádriceps",
                  steps: ["De pie, sujétate de algo firme con una mano y sube a las puntas de los pies.",
                          "Lleva las rodillas al frente y el torso atrás, en línea recta de las rodillas a la cabeza.",
                          "Baja hasta donde puedas con control y sube empujando con los cuádriceps."],
                  mistakes: "Doblar la cadera y volverlo una sentadilla normal. Bajar más de lo que tus rodillas aguantan. Soltarte del apoyo demasiado pronto.")
        case "split-squat":
            Guide(detail: "Mancuernas · un pie adelante · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["De pie con una mancuerna en cada mano, da un paso largo al frente y deja ahí los pies.",
                          "Baja recto hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el pie de adelante para subir. Termina las reps y cambia de lado."],
                  mistakes: "Pasos muy cortos. Dejar que la rodilla de adelante se vaya hacia adentro. Inclinar mucho el torso al frente.")
        case "sumo-squat":
            Guide(detail: "Mancuerna · pies muy abiertos · sentadilla", focus: "Piernas, aductores y glúteos",
                  steps: ["Pies bastante más abiertos que los hombros y puntas hacia afuera. Sostén una mancuerna colgando entre las piernas.",
                          "Baja con el pecho arriba, rodillas en la línea de los pies.",
                          "Empuja el piso para subir y aprieta los glúteos arriba."],
                  mistakes: "Dejar que las rodillas se vayan hacia adentro. Inclinar el torso al frente. Bajar a medias.")
        case "jump-squat":
            Guide(detail: "Peso corporal · sentadilla · salto", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Pies al ancho de los hombros. Baja a media sentadilla con los brazos atrás.",
                          "Salta lo más alto que puedas llevando los brazos arriba.",
                          "Cae suave sobre la punta de los pies y baja directo a la siguiente rep."],
                  mistakes: "Caer duro con las rodillas trabadas. Dejar que las rodillas se vayan hacia adentro al caer. Perder la forma por ir rápido.")
        case "wall-sit":
            Guide(detail: "Peso corporal · espalda en la pared · por tiempo", focus: "Piernas, cuádriceps",
                  steps: ["Apoya la espalda en la pared con los pies a un paso de ella.",
                          "Baja deslizando la espalda hasta que los muslos queden paralelos al piso.",
                          "Aguanta con las rodillas sobre los tobillos y la espalda pegada."],
                  mistakes: "Quedarte muy arriba. Apoyar las manos en los muslos. Aguantar la respiración.")
        case "single-leg-press":
            Guide(detail: "Máquina · prensa · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Siéntate con la espalda pegada al respaldo y un pie al centro de la plataforma.",
                          "Quita los seguros y baja la plataforma doblando la rodilla hacia el pecho.",
                          "Empuja con todo el pie hasta casi extender la pierna. Termina las reps y cambia de lado."],
                  mistakes: "Bajar tanto que la cadera se despega del asiento. Trabar la rodilla arriba. Dejar que la rodilla se vaya hacia adentro.")
        case "leg-extension":
            Guide(detail: "Máquina · sentado · extensión de rodilla", focus: "Piernas, cuádriceps",
                  steps: ["Siéntate con las rodillas alineadas con el eje de la máquina y el rodillo sobre los tobillos.",
                          "Sujétate de las manijas y extiende las piernas hasta que queden rectas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "No ajustar la máquina a tu tamaño. Patear el peso con impulso. Despegar la cadera del asiento.")
        case "standing-leg-curl":
            Guide(detail: "Máquina · de pie · por lado", focus: "Piernas, femorales",
                  steps: ["Ponte de pie en la máquina con el rodillo arriba del talón de la pierna de trabajo.",
                          "Dobla la rodilla y lleva el talón hacia el glúteo, sin mover el muslo.",
                          "Baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Mover la cadera para ayudarte. Soltar el peso de golpe al bajar. Hacer medio recorrido.")
        case "nordic-curl":
            Guide(detail: "Peso corporal · de rodillas · flexión de rodilla", focus: "Piernas, femorales",
                  steps: ["De rodillas sobre algo acolchado, con los talones sujetos bajo un apoyo o por alguien.",
                          "Con el cuerpo recto de las rodillas a la cabeza, déjate caer al frente lo más lento que puedas.",
                          "Detén la caída con las manos y empuja para regresar, ayudándote lo menos posible."],
                  mistakes: "Doblar la cadera al bajar. Dejarte caer rápido. Hacerlo sin calentar los femorales.")
        case "sumo-deadlift":
            Guide(detail: "Barra · pies abiertos · bisagra de cadera", focus: "Piernas, glúteos y aductores",
                  steps: ["Pies bastante más abiertos que los hombros, puntas hacia afuera y la barra sobre la mitad del pie.",
                          "Toma la barra entre las piernas con los brazos rectos, pecho arriba y espalda recta.",
                          "Empuja el piso abriendo las rodillas hasta quedar de pie, con la barra pegada al cuerpo.",
                          "Baja la barra por el mismo camino."],
                  mistakes: "Dejar que las rodillas se vayan hacia adentro. Subir la cadera antes que el pecho. Redondear la espalda.")
        case "stiff-leg-deadlift":
            Guide(detail: "Barra · piernas casi rectas · bisagra de cadera", focus: "Femorales y glúteos",
                  steps: ["De pie con la barra frente a los muslos y las rodillas apenas dobladas.",
                          "Lleva la cadera atrás y baja la barra cerca de las piernas, sin doblar más las rodillas.",
                          "Baja hasta sentir el estiramiento en los femorales, con la espalda recta.",
                          "Sube empujando la cadera al frente."],
                  mistakes: "Redondear la espalda para llegar más abajo. Trabar las rodillas por completo. Alejar la barra de las piernas.")
        case "db-romanian-deadlift":
            Guide(detail: "Mancuernas · de pie · bisagra de cadera", focus: "Femorales y glúteos",
                  steps: ["De pie con una mancuerna en cada mano frente a los muslos, rodillas un poco dobladas.",
                          "Lleva la cadera atrás y baja las mancuernas pegadas a las piernas, espalda recta.",
                          "Baja hasta sentir el estiramiento en los femorales y sube empujando la cadera al frente."],
                  mistakes: "Redondear la espalda. Doblar mucho las rodillas y volverlo sentadilla. Alejar las mancuernas de las piernas.")
        case "single-leg-rdl":
            Guide(detail: "Mancuernas · sobre una pierna · por lado", focus: "Femorales y glúteos",
                  steps: ["De pie sobre una pierna con la rodilla un poco doblada y una mancuerna en cada mano (o una sola en la mano contraria).",
                          "Inclina el torso al frente mientras la otra pierna sube atrás, en línea con la espalda.",
                          "Baja hasta sentir el estiramiento y regresa empujando la cadera al frente. Termina las reps y cambia de lado."],
                  mistakes: "Abrir la cadera hacia un lado. Redondear la espalda. Ir rápido y perder el equilibrio.")
        case "trap-bar-deadlift":
            Guide(detail: "Barra hexagonal · dentro de la barra · bisagra de cadera", focus: "Piernas, glúteos y espalda",
                  steps: ["Párate en el centro de la barra con los pies al ancho de la cadera.",
                          "Dobla cadera y rodillas para tomar las manijas; espalda recta y pecho arriba.",
                          "Aprieta el abdomen y empuja el piso hasta quedar de pie.",
                          "Baja la barra por el mismo camino, cadera primero."],
                  mistakes: "Redondear la espalda. Subir la cadera antes que el pecho. Echarte hacia atrás al terminar arriba.")
        case "good-morning":
            Guide(detail: "Barra · en la espalda · bisagra de cadera", focus: "Femorales y espalda baja",
                  steps: ["Barra sobre la parte alta de la espalda, pies al ancho de la cadera y rodillas un poco dobladas.",
                          "Lleva la cadera atrás e inclina el torso al frente con la espalda recta.",
                          "Baja hasta que el torso quede casi paralelo al piso o hasta donde tu espalda siga recta.",
                          "Sube empujando la cadera al frente."],
                  mistakes: "Redondear la espalda. Usar demasiado peso. Doblar mucho las rodillas y volverlo sentadilla.")
        case "walking-lunge":
            Guide(detail: "Mancuernas · avanzando · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["De pie con una mancuerna en cada mano.",
                          "Da un paso largo al frente y baja hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el pie de adelante y lleva el de atrás al frente para el siguiente paso."],
                  mistakes: "Dar pasos muy cortos. Dejar que la rodilla de adelante se vaya hacia adentro. Inclinar mucho el torso al frente.")
        case "reverse-lunge":
            Guide(detail: "Mancuernas · paso atrás · por lado", focus: "Piernas, glúteos y cuádriceps",
                  steps: ["De pie con una mancuerna en cada mano.",
                          "Da un paso largo hacia atrás y baja hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el pie de adelante para regresar. Alterna las piernas."],
                  mistakes: "Dar pasos muy cortos. Dejar que la rodilla de adelante se vaya hacia adentro. Empujar con la pierna de atrás.")
        case "barbell-lunge":
            Guide(detail: "Barra · en la espalda · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Barra sobre la parte alta de la espalda, pies al ancho de la cadera.",
                          "Da un paso largo al frente y baja hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el pie de adelante para regresar. Alterna las piernas."],
                  mistakes: "Dar pasos muy cortos. Poner los pies en una misma línea y perder el equilibrio. Inclinar mucho el torso al frente.")
        case "lateral-lunge":
            Guide(detail: "Mancuerna · paso al lado · por lado", focus: "Piernas, aductores y glúteos",
                  steps: ["De pie con una mancuerna frente al pecho.",
                          "Da un paso largo al lado y baja doblando esa rodilla, con la otra pierna recta.",
                          "Empuja con el pie que se movió para regresar al centro. Alterna los lados."],
                  mistakes: "Dejar que la rodilla se vaya hacia adentro. Levantar el talón de la pierna que dobla. Redondear la espalda.")
        case "curtsy-lunge":
            Guide(detail: "Mancuernas · paso atrás cruzado · por lado", focus: "Glúteos y piernas",
                  steps: ["De pie con una mancuerna en cada mano.",
                          "Da un paso atrás cruzando la pierna por detrás de la otra, en diagonal.",
                          "Baja hasta que la rodilla de atrás casi toque el piso y regresa empujando con el pie de adelante. Alterna las piernas."],
                  mistakes: "Cruzar tanto que la cadera se tuerce. Dejar que la rodilla de adelante se vaya hacia adentro. Inclinar mucho el torso al frente.")
        case "step-up":
            Guide(detail: "Mancuernas · un pie en el cajón · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["De frente a un cajón a la altura de las rodillas, con una mancuerna en cada mano.",
                          "Pon un pie completo en el cajón y empuja con esa pierna hasta quedar de pie arriba.",
                          "Baja despacio con la otra pierna. Termina las reps y cambia de lado."],
                  mistakes: "Impulsarte con la pierna de abajo. Usar un cajón tan alto que la cadera se tuerce. Dejar que la rodilla se vaya hacia adentro.")
        case "hip-adduction":
            Guide(detail: "Máquina · sentado · cierre de piernas", focus: "Piernas, aductores",
                  steps: ["Siéntate con la espalda pegada y las almohadillas en la parte interna de las rodillas.",
                          "Junta las piernas apretando la parte interna de los muslos.",
                          "Abre despacio hasta sentir el estiramiento."],
                  mistakes: "Soltar el peso de golpe al abrir. Abrir más de lo que tu cadera aguanta. Despegar la espalda para ayudarte.")
        case "seated-calf-raise":
            Guide(detail: "Máquina · sentado · elevación de talones", focus: "Pantorrillas, sóleo",
                  steps: ["Siéntate con la almohadilla sobre los muslos, justo arriba de las rodillas, y la punta de los pies en la plataforma.",
                          "Baja los talones lo más que puedas, sintiendo el estiramiento.",
                          "Sube a la punta de los pies lo más alto posible y aguanta un segundo arriba."],
                  mistakes: "Rebotar abajo. Hacer recorridos cortos. Empujar con las manos para ayudarte.")
        case "leg-press-calf-raise":
            Guide(detail: "Máquina · prensa · elevación de talones", focus: "Pantorrillas",
                  steps: ["Siéntate en la prensa con la punta de los pies en el borde bajo de la plataforma y las piernas casi rectas.",
                          "Deja que los talones bajen hacia ti, sintiendo el estiramiento.",
                          "Empuja con la punta de los pies lo más lejos posible y aguanta un segundo."],
                  mistakes: "Quitar los seguros con las piernas dobladas. Rebotar abajo. Doblar las rodillas para ayudarte.")
        case "single-leg-calf-raise":
            Guide(detail: "Mancuerna · en un escalón · por lado", focus: "Pantorrillas",
                  steps: ["Párate con la punta de un pie en un escalón y una mancuerna en la mano del mismo lado; sujétate con la otra.",
                          "Baja el talón lo más que puedas, sintiendo el estiramiento.",
                          "Sube a la punta del pie lo más alto posible y aguanta un segundo. Termina las reps y cambia de lado."],
                  mistakes: "Rebotar abajo. Hacer recorridos cortos. Doblar la rodilla para ayudarte.")
        case "box-jump":
            Guide(detail: "Peso corporal · cajón · salto", focus: "Piernas, potencia",
                  steps: ["De pie frente a un cajón, a medio paso.",
                          "Baja a media sentadilla con los brazos atrás y salta llevando los brazos arriba.",
                          "Cae suave sobre el cajón con los dos pies, en sentadilla.",
                          "Ponte de pie arriba y baja caminando, sin saltar hacia atrás."],
                  mistakes: "Usar un cajón tan alto que caes en cuclillas profundas. Caer duro con las rodillas trabadas. Saltar hacia atrás para bajar.")
        case "sled-push":
            Guide(detail: "Trineo · empuje caminando · por tiempo", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Toma los postes del trineo con los brazos extendidos y el cuerpo inclinado al frente.",
                          "Empuja con pasos cortos y rápidos, apoyando la punta de los pies.",
                          "Mantén la espalda recta y la cadera baja todo el recorrido."],
                  mistakes: "Subir la cadera y empujar solo con los brazos. Dar pasos largos y lentos. Redondear la espalda.")
        case "power-clean":
            Guide(detail: "Barra · desde el piso · tirón explosivo", focus: "Cuerpo completo, potencia",
                  steps: ["Pies al ancho de la cadera, barra sobre la mitad del pie; tómala con los brazos rectos y la espalda recta.",
                          "Sube la barra pegada a las piernas y, al pasar las rodillas, extiende la cadera con fuerza.",
                          "Jala con los hombros y mete los codos rápido bajo la barra para recibirla al frente de los hombros.",
                          "Recíbela con las rodillas un poco dobladas y ponte de pie."],
                  mistakes: "Jalar con los brazos antes de extender la cadera. Alejar la barra del cuerpo. Recibir la barra con los codos abajo.")
        case "db-thruster":
            Guide(detail: "Mancuernas · sentadilla y press · cuerpo completo", focus: "Piernas y hombros",
                  steps: ["De pie con las mancuernas a la altura de los hombros, pies al ancho de los hombros.",
                          "Baja en sentadilla hasta que la cadera llegue a la altura de las rodillas.",
                          "Sube con fuerza y usa ese impulso para empujar las mancuernas sobre la cabeza.",
                          "Baja las mancuernas a los hombros y sigue con la siguiente rep."],
                  mistakes: "Separar la sentadilla y el press en dos movimientos. Dejar que las rodillas se vayan hacia adentro. Arquear mucho la espalda baja arriba.")
        case "glute-bridge":
            Guide(detail: "Peso corporal o disco · en el piso · extensión de cadera", focus: "Glúteos",
                  steps: ["Acuéstate boca arriba con las rodillas dobladas y los pies en el piso al ancho de la cadera.",
                          "Sube la cadera apretando los glúteos hasta que el cuerpo quede en línea de las rodillas a los hombros.",
                          "Aguanta un segundo arriba y baja con control."],
                  mistakes: "Arquear la espalda baja en vez de extender la cadera. Empujar con las puntas de los pies. Bajar de golpe.")
        case "single-leg-hip-thrust":
            Guide(detail: "Peso corporal · espalda en un banco · por lado", focus: "Glúteos",
                  steps: ["Apoya la parte alta de la espalda en un banco con un pie en el piso y la otra pierna arriba.",
                          "Sube la cadera empujando con el talón hasta que el torso quede en línea con el muslo.",
                          "Baja con control. Termina las reps y cambia de lado."],
                  mistakes: "Dejar que la cadera se caiga de un lado. Arquear la espalda baja arriba. Empujar con la punta del pie.")
        case "machine-hip-thrust":
            Guide(detail: "Máquina · espalda apoyada · extensión de cadera", focus: "Glúteos",
                  steps: ["Apoya la espalda en el respaldo con el cinturón o la almohadilla sobre la cadera.",
                          "Pies firmes al ancho de la cadera, rodillas dobladas.",
                          "Sube la cadera hasta que el torso quede en línea con los muslos y aprieta los glúteos.",
                          "Baja con control."],
                  mistakes: "Arquear la espalda baja arriba en vez de extender la cadera. Pies muy lejos o muy cerca. Bajar de golpe.")
        case "hip-abduction":
            Guide(detail: "Máquina · sentado · apertura de piernas", focus: "Glúteos, parte lateral",
                  steps: ["Siéntate con la espalda pegada y las almohadillas en la parte externa de las rodillas.",
                          "Abre las piernas empujando hacia afuera con los glúteos.",
                          "Regresa despacio sin dejar que el peso choque."],
                  mistakes: "Soltar el peso de golpe al cerrar. Balancear el torso para abrir. Hacer recorridos cortos.")
        case "cable-hip-abduction":
            Guide(detail: "Polea baja · tobillera · por lado", focus: "Glúteos, parte lateral",
                  steps: ["Ponte la tobillera en la pierna de afuera y párate de lado a la polea; sujétate con una mano.",
                          "Con la pierna recta, llévala hacia afuera sin inclinar el torso.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Inclinar el torso para subir más la pierna. Girar el pie hacia arriba. Regresar de golpe.")
        case "cable-kickback":
            Guide(detail: "Polea baja · tobillera · por lado", focus: "Glúteos",
                  steps: ["Ponte la tobillera, colócate de frente a la polea e inclínate un poco, sujetándote con las manos.",
                          "Lleva la pierna hacia atrás apretando el glúteo, con la rodilla un poco doblada.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Arquear la espalda baja para subir más la pierna. Balancear la pierna con impulso. Girar la cadera hacia afuera.")
        case "machine-glute-kickback":
            Guide(detail: "Máquina · apoyado al frente · por lado", focus: "Glúteos",
                  steps: ["Apoya el pecho o los antebrazos en la máquina y pon el pie de trabajo en la plataforma.",
                          "Empuja la plataforma hacia atrás y arriba hasta extender la cadera.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Arquear la espalda baja al final. Soltar el peso de golpe. Girar la cadera hacia afuera.")
        case "cable-pull-through":
            Guide(detail: "Polea baja · cuerda entre las piernas · bisagra de cadera", focus: "Glúteos y femorales",
                  steps: ["De espaldas a la polea baja, toma la cuerda entre las piernas y da dos pasos al frente.",
                          "Lleva la cadera atrás con la espalda recta, dejando que la cuerda pase entre las piernas.",
                          "Sube empujando la cadera al frente y aprieta los glúteos."],
                  mistakes: "Doblar mucho las rodillas y volverlo sentadilla. Jalar con los brazos. Redondear la espalda.")
        case "kettlebell-swing":
            Guide(detail: "Pesa rusa · de pie · bisagra explosiva", focus: "Glúteos y femorales",
                  steps: ["Pies un poco más abiertos que la cadera y la pesa en el piso, un paso al frente.",
                          "Toma la pesa con las dos manos y llévala atrás entre las piernas, cadera atrás y espalda recta.",
                          "Extiende la cadera con fuerza para que la pesa suba al frente hasta la altura del pecho.",
                          "Deja que baje y repite llevando la cadera atrás."],
                  mistakes: "Subir la pesa con los brazos. Doblar mucho las rodillas y volverlo sentadilla. Redondear la espalda abajo.")
        case "smith-rdl":
            Guide(detail: "Máquina Smith · barra al frente · bisagra de cadera", focus: "Femorales y glúteos",
                  steps: ["Párate con la barra de la Smith frente a los muslos, pies al ancho de la cadera y rodillas un poco dobladas.",
                          "Gira la barra para soltarla y lleva la cadera atrás, bajando la barra pegada a las piernas.",
                          "Baja hasta sentir el estiramiento en los femorales, con la espalda recta.",
                          "Sube empujando la cadera al frente y aprieta los glúteos."],
                  mistakes: "Redondear la espalda para llegar más abajo. Doblar mucho las rodillas y volverlo sentadilla. Pararte tan lejos de la barra que te jala al frente.")
        case "smith-bulgarian-split-squat":
            Guide(detail: "Máquina Smith · pie de atrás en un banco · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Pon un banco detrás de la Smith. Barra sobre la parte alta de la espalda y el empeine de atrás sobre el banco.",
                          "El pie de adelante va un paso largo al frente, para que la rodilla no se adelante de más.",
                          "Gira la barra para soltarla y baja recto hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el pie de adelante para subir. Termina las reps y cambia de lado."],
                  mistakes: "Poner el pie de adelante muy cerca del banco. Empujar con la pierna de atrás. Dejar que la rodilla de adelante se vaya hacia adentro.")
        case "smith-hip-thrust":
            Guide(detail: "Máquina Smith · espalda en un banco · extensión de cadera", focus: "Glúteos",
                  steps: ["Apoya la parte alta de la espalda en un banco bajo la Smith, con la barra sobre la cadera (usa una almohadilla).",
                          "Pies firmes al ancho de la cadera y rodillas dobladas.",
                          "Gira la barra para soltarla y sube la cadera hasta que el torso quede en línea con los muslos; aprieta los glúteos.",
                          "Baja con control y pon los seguros al terminar."],
                  mistakes: "Arquear la espalda baja arriba en vez de extender la cadera. Pies muy lejos o muy cerca. Bajar de golpe.")
        case "smith-calf-raise":
            Guide(detail: "Máquina Smith · en un escalón · elevación de talones", focus: "Pantorrillas",
                  steps: ["Pon un escalón bajo la Smith y la punta de los pies en la orilla, con la barra en la parte alta de la espalda.",
                          "Gira la barra para soltarla y baja los talones lo más que puedas, sintiendo el estiramiento.",
                          "Sube a la punta de los pies lo más alto posible y aguanta un segundo arriba."],
                  mistakes: "Rebotar abajo. Hacer recorridos cortos. Doblar las rodillas para ayudarte.")
        case "donkey-calf-raise":
            Guide(detail: "Máquina · cadera doblada · elevación de talones", focus: "Pantorrillas",
                  steps: ["Párate con la punta de los pies en el escalón, dobla la cadera y apoya los antebrazos al frente.",
                          "Acomoda el cojín sobre la cadera, con las rodillas casi rectas.",
                          "Baja los talones lo más que puedas y sube a la punta de los pies lo más alto posible. Aguanta un segundo."],
                  mistakes: "Doblar las rodillas para empujar. Rebotar abajo. Redondear la espalda.")
        case "belt-squat":
            Guide(detail: "Máquina · cinturón en la cadera · sentadilla", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Ponte el cinturón en la cadera y engánchalo a la cadena. Pies al ancho de los hombros en las plataformas.",
                          "Apoya las manos en el manubrio solo para equilibrarte y quita el seguro.",
                          "Baja doblando cadera y rodillas hasta que los muslos queden paralelos al piso.",
                          "Empuja con todo el pie para subir."],
                  mistakes: "Jalar el manubrio para subir. Levantar los talones. Bajar a medias.")
        case "pistol-squat":
            Guide(detail: "Peso corporal · sobre una pierna · por lado", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["De pie sobre una pierna, con la otra un poco al frente y los brazos estirados.",
                          "Baja doblando la rodilla de apoyo mientras la otra pierna se estira al frente.",
                          "Baja hasta donde puedas con el talón en el piso y sube empujando con todo el pie. Termina las reps y cambia de lado."],
                  mistakes: "Despegar el talón de apoyo. Dejar que la rodilla se vaya hacia adentro. Dejarte caer abajo sin control (al principio, ayúdate de un poste o un cajón).")
        case "glute-ham-raise":
            Guide(detail: "Banco GHD · rodillas en el cojín · flexión de rodilla", focus: "Femorales y glúteos",
                  steps: ["Ajusta el banco para que las rodillas queden justo detrás del cojín y los tobillos bajo el rodillo, con los pies contra la placa.",
                          "Empieza con el cuerpo recto y horizontal, de las rodillas a la cabeza.",
                          "Empuja los pies contra la placa y dobla las rodillas para subir hasta quedar vertical, sin doblar la cadera.",
                          "Baja despacio hasta quedar horizontal."],
                  mistakes: "Doblar la cadera para subir. Ajustar el cojín muy lejos de las rodillas. Dejarte caer de golpe.")
        case "reverse-hyperextension":
            Guide(detail: "Máquina · boca abajo · extensión de cadera", focus: "Glúteos y espalda baja",
                  steps: ["Acuéstate boca abajo con la cadera en la orilla del cojín y los tobillos bajo el rodillo.",
                          "Sujétate de las manijas con las piernas colgando.",
                          "Sube las piernas rectas apretando los glúteos hasta que queden en línea con el tronco.",
                          "Baja con control, sin dejar que el péndulo te jale."],
                  mistakes: "Subir las piernas más arriba de la línea del tronco. Balancearte con impulso. Doblar mucho las rodillas.")
        case "cable-hip-adduction":
            Guide(detail: "Polea baja · tobillera · por lado", focus: "Piernas, aductores",
                  steps: ["Ponte la tobillera en la pierna más cerca de la polea y párate de lado a ella; sujétate con una mano.",
                          "Deja que la polea abra la pierna hacia afuera.",
                          "Junta la pierna cruzándola un poco por delante de la otra, sin inclinar el torso.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Inclinar el torso para ayudarte. Doblar la rodilla. Regresar de golpe.")
        case "quadruped-glute-kickback":
            Guide(detail: "Peso corporal · en cuatro puntos · por lado", focus: "Glúteos",
                  steps: ["En cuatro puntos: manos bajo los hombros y rodillas bajo la cadera.",
                          "Con la rodilla doblada en ángulo recto, sube la pierna empujando la planta hacia el techo.",
                          "Sube hasta que el muslo quede en línea con la espalda y aprieta el glúteo.",
                          "Baja despacio. Termina las reps y cambia de lado."],
                  mistakes: "Arquear la espalda baja para subir más. Girar la cadera hacia afuera. Balancear la pierna con impulso.")
        case "band-lateral-walk":
            Guide(detail: "Banda · media sentadilla · pasos al lado", focus: "Glúteos, parte lateral",
                  steps: ["Ponte la banda arriba de los tobillos o de las rodillas y baja a media sentadilla.",
                          "Da un paso al lado con un pie, manteniendo la banda estirada.",
                          "Acerca el otro pie sin juntar del todo los pies. Da los pasos hacia un lado y regresa."],
                  mistakes: "Pararte derecho y perder la media sentadilla. Dejar que las rodillas se vayan hacia adentro. Juntar los pies y aflojar la banda.")
        case "pause-squat":
            Guide(detail: "Barra · pausa abajo · sentadilla", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Barra sobre la parte alta de la espalda y pies al ancho de los hombros.",
                          "Baja controlado hasta que los muslos queden paralelos al piso o un poco más abajo.",
                          "Quédate quieto abajo dos o tres segundos sin aflojar el abdomen.",
                          "Empuja el piso con todo el pie para subir, sin rebotar."],
                  mistakes: "Rebotar en lugar de hacer la pausa. Aflojarte abajo y perder la espalda recta. Usar el mismo peso que en la sentadilla normal.")
        case "smith-front-squat":
            Guide(detail: "Máquina Smith · barra al frente de los hombros · sentadilla guiada", focus: "Piernas, cuádriceps",
                  steps: ["Ponte bajo la barra y apóyala en la parte de adelante de los hombros, con los codos altos.",
                          "Pies al ancho de los hombros, un poco adelante de la barra. Gira la barra para soltarla.",
                          "Baja con el torso derecho hasta que los muslos queden paralelos al piso.",
                          "Empuja con todo el pie para subir sin bajar los codos."],
                  mistakes: "Dejar caer los codos. Poner los pies justo bajo la barra. Levantar los talones.")
        case "landmine-squat":
            Guide(detail: "Barra en landmine · punta al pecho · sentadilla", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Toma la punta de la barra con las dos manos y sostenla contra el pecho, de frente al ancla.",
                          "Pies un poco más abiertos que los hombros y el cuerpo un poco inclinado hacia la barra.",
                          "Baja la cadera entre las piernas hasta que los muslos queden paralelos al piso.",
                          "Empuja el piso para subir con la barra pegada al pecho."],
                  mistakes: "Separar la barra del pecho. Dejar que las rodillas se vayan hacia adentro. Pararte demasiado cerca del ancla.")
        case "kb-goblet-squat":
            Guide(detail: "Pesa rusa · al pecho · sentadilla", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Sostén la pesa rusa por los lados del asa, pegada al pecho y con la bola hacia abajo.",
                          "Pies un poco más abiertos que los hombros y las puntas un poco hacia afuera.",
                          "Baja con el pecho alto hasta que los codos queden entre las rodillas.",
                          "Empuja con todo el pie para subir."],
                  mistakes: "Separar la pesa del pecho. Redondear la espalda abajo. Levantar los talones.")
        case "kb-sumo-squat":
            Guide(detail: "Pesa rusa · pies muy abiertos · sentadilla", focus: "Piernas, aductores y glúteos",
                  steps: ["Pies muy abiertos con las puntas hacia afuera; sostén la pesa rusa del asa con las dos manos, colgando entre las piernas.",
                          "Baja la cadera derecho hacia abajo, con el pecho alto y las rodillas en la línea de los pies.",
                          "Baja hasta que la pesa casi toque el piso y sube apretando los glúteos."],
                  mistakes: "Dejar que las rodillas se vayan hacia adentro. Inclinarte al frente en lugar de bajar la cadera. Balancear la pesa.")
        case "cossack-squat":
            Guide(detail: "Peso corporal · de lado a lado · sentadilla", focus: "Piernas, aductores y glúteos",
                  steps: ["Abre los pies mucho más que los hombros, con las puntas un poco hacia afuera.",
                          "Baja sobre una pierna llevando la cadera atrás, mientras la otra se queda estirada con la punta hacia arriba.",
                          "Baja lo más que puedas con el talón apoyado y regresa al centro. Alterna los lados."],
                  mistakes: "Levantar el talón de la pierna que baja. Doblar la pierna estirada. Redondear la espalda para llegar más abajo.")
        case "reverse-hack-squat":
            Guide(detail: "Máquina · de frente al respaldo · sentadilla guiada", focus: "Glúteos y femorales",
                  steps: ["Párate de frente a la máquina con el pecho contra el respaldo y los hombros bajo las almohadillas.",
                          "Pies a la mitad de la plataforma, al ancho de la cadera. Quita el seguro.",
                          "Lleva la cadera atrás y baja hasta que los muslos queden paralelos a la plataforma.",
                          "Empuja con los talones para subir y aprieta los glúteos arriba."],
                  mistakes: "Despegar el pecho del respaldo. Bajar solo doblando las rodillas, sin llevar la cadera atrás. Bloquear las rodillas de golpe arriba.")
        case "horizontal-leg-press":
            Guide(detail: "Máquina · sentado · empuje de piernas", focus: "Piernas, cuádriceps y glúteos",
                  steps: ["Ajusta el asiento para que, con los pies en la plataforma, las rodillas queden dobladas a 90°.",
                          "Pies al ancho de la cadera en el centro de la plataforma; toma las manijas.",
                          "Empuja hasta casi estirar las piernas sin bloquear las rodillas.",
                          "Regresa despacio sin despegar la espalda baja del respaldo."],
                  mistakes: "Bloquear las rodillas al final. Despegar la cadera del asiento. Empujar con las puntas.")
        case "single-leg-extension":
            Guide(detail: "Máquina · sentado · una pierna a la vez", focus: "Cuádriceps",
                  steps: ["Ajusta el respaldo para que la rodilla quede en línea con el eje de la máquina y el rodillo sobre el tobillo.",
                          "Pasa una sola pierna bajo el rodillo y sujeta las manijas.",
                          "Estira la pierna hasta arriba, aprieta un segundo y baja despacio.",
                          "Termina las repeticiones y cambia de pierna."],
                  mistakes: "Patear para subir el peso. Despegar la cadera del asiento. Dejar caer el peso al bajar.")
        case "smith-lunge":
            Guide(detail: "Máquina Smith · barra en la espalda · un pie adelante", focus: "Piernas y glúteos",
                  steps: ["Barra sobre la parte alta de la espalda; da un paso largo al frente con un pie y deja el otro atrás sobre la punta.",
                          "Gira la barra para soltarla y baja derecho hasta que la rodilla de atrás casi toque el piso.",
                          "Empuja con el talón de adelante para subir. Termina las repeticiones y cambia de pierna."],
                  mistakes: "Dar un paso tan corto que la rodilla pasa mucho la punta del pie. Empujar con la pierna de atrás. Inclinar el torso al frente.")
        case "jumping-lunge":
            Guide(detail: "Peso corporal · explosivo · zancada", focus: "Piernas y potencia",
                  steps: ["Empieza en zancada, con un pie adelante y la rodilla de atrás cerca del piso.",
                          "Salta hacia arriba con fuerza y cambia las piernas en el aire.",
                          "Cae suave en zancada con la otra pierna adelante y sigue con el siguiente salto."],
                  mistakes: "Caer con las piernas rígidas. Dejar que la rodilla de adelante se vaya hacia adentro. Seguir cuando ya no saltas con fuerza.")
        case "broad-jump":
            Guide(detail: "Peso corporal · explosivo · salto al frente", focus: "Piernas y potencia",
                  steps: ["Párate con los pies al ancho de la cadera.",
                          "Lleva los brazos atrás y baja la cadera en un cuarto de sentadilla.",
                          "Salta lo más lejos que puedas lanzando los brazos al frente.",
                          "Cae con los dos pies y las rodillas dobladas, y quédate firme antes del siguiente salto."],
                  mistakes: "Caer con las piernas rígidas. Dejar que las rodillas se vayan hacia adentro al caer. Encadenar saltos sin estabilizarte.")
        case "ball-leg-curl":
            Guide(detail: "Pelota · boca arriba · curl femoral", focus: "Femorales y glúteos",
                  steps: ["Acuéstate boca arriba con los talones sobre la pelota y los brazos en el piso a los lados.",
                          "Sube la cadera hasta que el cuerpo quede en línea recta de los hombros a los talones.",
                          "Sin bajar la cadera, dobla las rodillas y trae la pelota hacia los glúteos.",
                          "Estira las piernas despacio y repite."],
                  mistakes: "Dejar caer la cadera al doblar las rodillas. Empujar con los brazos. Ir rápido y perder el control de la pelota.")
        case "kb-rdl":
            Guide(detail: "Pesa rusa · bisagra de cadera · rodillas casi rectas", focus: "Femorales y glúteos",
                  steps: ["De pie con los pies al ancho de la cadera y la pesa rusa colgando del asa con las dos manos.",
                          "Con las rodillas un poco dobladas, lleva la cadera atrás y baja la pesa pegada a las piernas.",
                          "Baja hasta sentir el estiramiento en los femorales, con la espalda recta.",
                          "Empuja la cadera al frente para subir y aprieta los glúteos arriba."],
                  mistakes: "Redondear la espalda. Doblar mucho las rodillas y convertirlo en sentadilla. Separar la pesa de las piernas.")
        case "db-hip-thrust":
            Guide(detail: "Mancuerna · espalda en el banco · empuje de cadera", focus: "Glúteos",
                  steps: ["Apoya la parte alta de la espalda en la orilla de un banco y pon una mancuerna atravesada sobre la cadera.",
                          "Pies plantados al ancho de la cadera; sujeta la mancuerna de las cabezas.",
                          "Sube la cadera hasta que el cuerpo quede recto de los hombros a las rodillas y aprieta los glúteos.",
                          "Baja despacio sin tocar el piso con la cadera."],
                  mistakes: "Arquear la espalda baja arriba. Empujar con las puntas. Dejar que la mancuerna ruede.")
        case "band-glute-kickback":
            Guide(detail: "Banda · en cuatro puntos · patada atrás", focus: "Glúteos",
                  steps: ["En cuatro puntos, pasa la banda por la planta de un pie y sujeta las puntas bajo las manos.",
                          "Empuja el pie hacia atrás y arriba hasta estirar la pierna a la altura de la cadera.",
                          "Regresa despacio la rodilla hacia el pecho. Termina las repeticiones y cambia de pierna."],
                  mistakes: "Arquear la espalda baja al estirar la pierna. Girar la cadera hacia un lado. Soltar la tensión de golpe al regresar.")
        case "fire-hydrant":
            Guide(detail: "Peso corporal · en cuatro puntos · apertura de cadera", focus: "Glúteos, parte lateral",
                  steps: ["En cuatro puntos, con las manos bajo los hombros y las rodillas bajo la cadera.",
                          "Sin cambiar el doblez de la rodilla, abre una pierna hacia el lado hasta que el muslo quede casi a la altura de la cadera.",
                          "Baja despacio. Termina las repeticiones y cambia de pierna."],
                  mistakes: "Inclinar el cuerpo hacia el otro lado para subir más. Arquear la espalda. Subir la pierna con impulso.")
        case "band-hip-abduction":
            Guide(detail: "Banda · sentado · apertura de rodillas", focus: "Glúteos, parte lateral",
                  steps: ["Siéntate en la orilla de un banco con la banda arriba de las rodillas y los pies al ancho de la cadera.",
                          "Inclínate un poco al frente con la espalda recta y apoya las manos en el banco.",
                          "Abre las rodillas contra la banda lo más que puedas, aguanta un segundo y regresa despacio."],
                  mistakes: "Despegar los pies del piso. Dejar que la banda te cierre las rodillas de golpe. Usar una banda tan dura que apenas abres.")
        case "clamshell":
            Guide(detail: "Banda · acostado de lado · apertura de rodilla", focus: "Glúteos, parte lateral",
                  steps: ["Acuéstate de lado con la banda arriba de las rodillas, las rodillas dobladas al frente y los pies juntos.",
                          "Sin separar los pies, abre la rodilla de arriba lo más que puedas.",
                          "Cierra despacio. Termina las repeticiones y cambia de lado."],
                  mistakes: "Girar la cadera hacia atrás para abrir más. Separar los pies. Ir rápido sin controlar el regreso.")
        case "side-lying-leg-raise":
            Guide(detail: "Peso corporal · acostado de lado · pierna recta", focus: "Glúteos, parte lateral",
                  steps: ["Acuéstate de lado con las piernas estiradas, una sobre otra, y apoya la cabeza en el brazo o en el antebrazo.",
                          "Sube la pierna de arriba recta, con la punta mirando al frente, hasta un poco arriba de la cadera.",
                          "Baja despacio sin dejarla caer. Termina las repeticiones y cambia de lado."],
                  mistakes: "Girar la punta del pie hacia el techo. Echar la cadera hacia atrás. Subir la pierna con impulso.")
        case "copenhagen-plank":
            Guide(detail: "Peso corporal · de lado · pierna de arriba en el banco", focus: "Aductores y core",
                  steps: ["Acuéstate de lado junto a un banco, con el antebrazo de abajo en el piso bajo el hombro.",
                          "Pon el pie o la rodilla de la pierna de arriba sobre el banco.",
                          "Sube la cadera hasta que el cuerpo quede recto y lleva la pierna de abajo hacia el banco.",
                          "Aguanta el tiempo indicado y cambia de lado."],
                  mistakes: "Dejar caer la cadera. Girar el torso hacia el piso. Aguantar la respiración.")
        case "db-calf-raise":
            Guide(detail: "Mancuernas · de pie en un escalón · pantorrilla", focus: "Pantorrillas",
                  steps: ["Párate con las puntas en la orilla de un escalón y una mancuerna en cada mano, a los lados.",
                          "Baja los talones hasta sentir el estiramiento en las pantorrillas.",
                          "Sube lo más alto que puedas sobre las puntas, aguanta un segundo y baja despacio."],
                  mistakes: "Rebotar abajo. Doblar las rodillas para ayudarte. Hacer medio recorrido.")
        case "barbell-calf-raise":
            Guide(detail: "Barra · en la espalda · pantorrilla de pie", focus: "Pantorrillas",
                  steps: ["Saca la barra del rack sobre la parte alta de la espalda y pon las puntas en un escalón o un disco.",
                          "Con las rodillas casi rectas, baja los talones hasta sentir el estiramiento.",
                          "Sube lo más alto que puedas sobre las puntas, aguanta un segundo y baja despacio."],
                  mistakes: "Rebotar abajo. Perder el equilibrio por subir demasiado rápido. Hacer medio recorrido.")
        case "bodyweight-calf-raise":
            Guide(detail: "Peso corporal · de pie · pantorrilla", focus: "Pantorrillas",
                  steps: ["Párate derecho con los pies al ancho de la cadera; si quieres más recorrido, pon las puntas en un escalón.",
                          "Sube lo más alto que puedas sobre las puntas y aguanta un segundo.",
                          "Baja despacio hasta apoyar los talones."],
                  mistakes: "Ir rápido y rebotar. Cargar el peso en los dedos pequeños. Doblar las rodillas.")
        case "tibialis-raise":
            Guide(detail: "Peso corporal · espalda en la pared · puntas arriba", focus: "Espinillas (tibial)",
                  steps: ["Recarga la espalda en la pared con los talones unos 30 cm adelante.",
                          "Con las piernas rectas, sube las puntas de los pies lo más que puedas hacia las espinillas.",
                          "Baja despacio sin dejar que las puntas descansen del todo en el piso."],
                  mistakes: "Doblar las rodillas. Ir rápido y rebotar. Pararte tan cerca de la pared que casi no hay recorrido.")
        case "low-bar-squat":
            Guide(detail: "Barra · baja en la espalda · sentadilla", focus: "Glúteos, femorales y cuádriceps",
                  steps: ["Pon la barra unos centímetros más abajo que en la sentadilla normal, sobre la parte de atrás de los hombros.",
                          "Toma la barra más abierto y mete los codos hacia atrás para que no resbale.",
                          "Lleva la cadera atrás e inclina más el torso al frente al bajar, hasta que los muslos queden paralelos al piso.",
                          "Empuja el piso con todo el pie y sube la cadera y el pecho al mismo tiempo."],
                  mistakes: "Dejar que la barra se resbale por la espalda. Subir primero la cadera y doblarte al frente. Cargar el peso en las muñecas.")
        case "heel-elevated-goblet-squat":
            Guide(detail: "Mancuerna · talones sobre un disco · sentadilla", focus: "Cuádriceps",
                  steps: ["Pon los talones sobre un disco o una cuña y los pies al ancho de la cadera.",
                          "Sostén la mancuerna parada contra el pecho.",
                          "Baja con el torso derecho y deja que las rodillas pasen las puntas, lo más abajo que puedas.",
                          "Empuja con todo el pie para subir."],
                  mistakes: "Inclinarte al frente como en una sentadilla normal. Separar la mancuerna del pecho. Poner los talones tan altos que te vas de puntas.")
        case "leg-press-high-feet":
            Guide(detail: "Máquina · pies arriba en la plataforma · empuje de piernas", focus: "Glúteos y femorales",
                  steps: ["Siéntate con la espalda pegada al respaldo y pon los pies en la parte alta de la plataforma, al ancho de la cadera.",
                          "Quita los seguros y baja la plataforma llevando las rodillas hacia el pecho.",
                          "Empuja con los talones hasta casi estirar las piernas, sin bloquear las rodillas."],
                  mistakes: "Despegar la cadera del asiento abajo. Empujar con las puntas. Poner los pies tan altos que los talones se levantan.")
        case "leg-press-low-feet":
            Guide(detail: "Máquina · pies abajo en la plataforma · empuje de piernas", focus: "Cuádriceps",
                  steps: ["Siéntate con la espalda pegada al respaldo y pon los pies en la parte baja de la plataforma, al ancho de la cadera.",
                          "Quita los seguros y baja despacio, dejando que las rodillas pasen las puntas.",
                          "Empuja con todo el pie hasta casi estirar las piernas."],
                  mistakes: "Levantar los talones de la plataforma. Bajar tanto que la cadera se despega. Bloquear las rodillas arriba.")
        case "leg-press-wide-stance":
            Guide(detail: "Máquina · pies abiertos y puntas afuera · empuje de piernas", focus: "Aductores, glúteos y cuádriceps",
                  steps: ["Pon los pies más abiertos que los hombros, con las puntas un poco hacia afuera.",
                          "Quita los seguros y baja llevando las rodillas hacia afuera, en la línea de los pies.",
                          "Empuja con todo el pie hasta casi estirar las piernas."],
                  mistakes: "Dejar que las rodillas se vayan hacia adentro. Despegar la cadera abajo. Abrir los pies tanto que se salen de la plataforma.")
        case "wide-stance-squat":
            Guide(detail: "Barra · pies muy abiertos · sentadilla", focus: "Aductores, glúteos y cuádriceps",
                  steps: ["Barra sobre la parte alta de la espalda y pies bastante más abiertos que los hombros, con las puntas hacia afuera.",
                          "Baja la cadera derecho hacia abajo, empujando las rodillas hacia afuera.",
                          "Baja hasta que los muslos queden paralelos al piso y sube apretando los glúteos."],
                  mistakes: "Dejar que las rodillas se vayan hacia adentro. Inclinarte al frente en lugar de bajar la cadera. Levantar los talones.")
        case "smith-squat-feet-forward":
            Guide(detail: "Máquina Smith · pies al frente de la barra · sentadilla guiada", focus: "Cuádriceps y glúteos",
                  steps: ["Barra sobre la parte alta de la espalda y pies unos 30 cm al frente de la barra, al ancho de los hombros.",
                          "Gira la barra para soltarla y baja recargando la espalda en ella, con el torso casi vertical.",
                          "Baja hasta que los muslos queden paralelos al piso y empuja con todo el pie para subir."],
                  mistakes: "Poner los pies tan adelante que los talones se levantan al subir. Bajar solo un cuarto. Despegar la espalda de la barra.")
        case "deficit-deadlift":
            Guide(detail: "Barra · parado sobre un disco · desde el piso", focus: "Espalda baja, glúteos y femorales",
                  steps: ["Párate sobre un disco o una plataforma de 3 a 5 cm, con la barra sobre la mitad del pie.",
                          "Baja la cadera un poco más que en el peso muerto normal y toma la barra con la espalda recta.",
                          "Empuja el piso con las piernas y sube con la barra pegada a las piernas hasta quedar derecho.",
                          "Baja la barra con control hasta el piso."],
                  mistakes: "Usar un déficit tan alto que se redondea la espalda. Usar el mismo peso que en el peso muerto normal. Dejar que la barra se separe de las piernas.")
        case "pause-deadlift":
            Guide(detail: "Barra · pausa abajo de las rodillas · desde el piso", focus: "Espalda baja, glúteos y femorales",
                  steps: ["Prepárate como en el peso muerto normal: barra sobre la mitad del pie y espalda recta.",
                          "Despega la barra del piso y detente uno o dos segundos justo abajo de las rodillas.",
                          "Sin perder la posición, termina de subir hasta quedar derecho y baja con control."],
                  mistakes: "Aflojar la espalda en la pausa. Hacer la pausa tan arriba que ya es un rack pull. Dejar que la cadera suba antes que la barra.")
        case "deficit-sumo-squat":
            Guide(detail: "Mancuerna · un pie en cada escalón · sentadilla sumo", focus: "Aductores y glúteos",
                  steps: ["Pon un pie en cada escalón o banco bajo, bien abiertos y con las puntas hacia afuera.",
                          "Sostén una mancuerna con las dos manos colgando entre las piernas.",
                          "Baja la cadera hasta que la mancuerna pase por debajo de los escalones, con el pecho alto.",
                          "Sube empujando con los talones y aprieta los glúteos arriba."],
                  mistakes: "Usar escalones inestables o muy separados. Dejar que las rodillas se vayan hacia adentro. Redondear la espalda para bajar más.")
        case "front-foot-elevated-split-squat":
            Guide(detail: "Mancuernas · pie de adelante sobre un escalón · una pierna", focus: "Cuádriceps y glúteos",
                  steps: ["Pon el pie de adelante sobre un escalón o disco de 5 a 10 cm y el de atrás en el piso, con una mancuerna en cada mano.",
                          "Baja la rodilla de atrás hacia el piso, con el torso derecho.",
                          "Baja más que en la sentadilla dividida normal y sube empujando con el pie de adelante.",
                          "Termina las repeticiones y cambia de pierna."],
                  mistakes: "Pegar los pies en la misma línea y perder el equilibrio. Empujar con el pie de atrás. Usar un escalón tan alto que la rodilla de atrás no baja.")
        case "deficit-reverse-lunge":
            Guide(detail: "Mancuernas · parado sobre un escalón · paso atrás", focus: "Glúteos y cuádriceps",
                  steps: ["Párate sobre un escalón o disco de 5 a 10 cm con una mancuerna en cada mano.",
                          "Da un paso largo hacia atrás, bajando del escalón con ese pie.",
                          "Baja hasta que la rodilla de atrás casi toque el piso, con el peso en el pie de adelante.",
                          "Empuja con el pie de adelante para regresar al escalón."],
                  mistakes: "Dar el paso tan corto que la rodilla de adelante se va muy al frente. Rebotar la rodilla en el piso. Empujar con la pierna de atrás para subir.")
        case "lateral-step-up":
            Guide(detail: "Mancuernas · de lado al cajón · una pierna", focus: "Cuádriceps y glúteo medio",
                  steps: ["Párate de lado junto a un cajón o banco bajo, con una mancuerna en cada mano.",
                          "Pon todo el pie de cerca sobre el cajón.",
                          "Sube empujando con ese pie hasta estirar la pierna, sin impulsarte con el pie del piso.",
                          "Baja despacio y termina las repeticiones antes de cambiar de lado."],
                  mistakes: "Impulsarte con el pie de abajo. Dejar que la rodilla se vaya hacia adentro. Usar un cajón tan alto que se te sube la cadera.")
        case "single-leg-lying-leg-curl":
            Guide(detail: "Máquina · boca abajo · una pierna a la vez", focus: "Femorales",
                  steps: ["Acuéstate boca abajo con las rodillas justo fuera del cojín y el rodillo sobre los tobillos.",
                          "Saca una pierna del rodillo y sujeta las manijas.",
                          "Dobla la pierna hasta llevar el talón cerca del glúteo, sin levantar la cadera.",
                          "Baja despacio, termina las repeticiones y cambia de pierna."],
                  mistakes: "Levantar la cadera del cojín. Girar el cuerpo hacia el lado que trabaja. Dejar caer el peso.")
        case "single-leg-seated-leg-curl":
            Guide(detail: "Máquina · sentado · una pierna a la vez", focus: "Femorales",
                  steps: ["Ajusta el respaldo para que la rodilla quede en línea con el eje y baja el cojín de los muslos.",
                          "Pon solo una pierna sobre el rodillo, con la otra fuera.",
                          "Dobla la pierna llevando el talón abajo y atrás lo más que puedas.",
                          "Regresa despacio, termina las repeticiones y cambia de pierna."],
                  mistakes: "Despegar la cadera del asiento. Regresar de golpe. Inclinarte al frente para mover más peso.")
        case "pause-hip-thrust":
            Guide(detail: "Barra · pausa arriba · espalda en el banco", focus: "Glúteos",
                  steps: ["Apoya la parte alta de la espalda en el banco con la barra sobre la cadera y los pies al ancho de la cadera.",
                          "Sube la cadera hasta que el torso quede paralelo al piso.",
                          "Aguanta dos o tres segundos arriba apretando los glúteos, con la barbilla hacia el pecho.",
                          "Baja con control y repite."],
                  mistakes: "Arquear la espalda baja en la pausa en lugar de apretar los glúteos. Hacer la pausa muy corta. Empujar con las puntas.")
        case "frog-pump":
            Guide(detail: "Peso corporal · plantas juntas · puente en el piso", focus: "Glúteos",
                  steps: ["Acuéstate boca arriba, junta las plantas de los pies y deja caer las rodillas hacia afuera.",
                          "Acerca los talones a la cadera lo que puedas.",
                          "Sube la cadera apretando los glúteos y baja sin descansar en el piso. Haz muchas repeticiones seguidas."],
                  mistakes: "Arquear la espalda baja para subir más. Separar las plantas. Ir tan rápido que ya no aprietas arriba.")
        case "b-stance-hip-thrust":
            Guide(detail: "Barra · un pie adelante de apoyo · espalda en el banco", focus: "Glúteos",
                  steps: ["Prepárate como en el hip thrust, pero adelanta un pie unos 15 cm y apóyalo solo en el talón.",
                          "Carga casi todo el peso en el otro pie; el de adelante solo ayuda a equilibrarte.",
                          "Sube la cadera hasta que el torso quede paralelo al piso, aprieta y baja con control.",
                          "Termina las repeticiones y cambia de lado."],
                  mistakes: "Empujar fuerte con el pie de apoyo. Girar la cadera hacia un lado. Arquear la espalda baja arriba.")
        case "b-stance-rdl":
            Guide(detail: "Mancuernas · un pie de apoyo atrás · bisagra de cadera", focus: "Femorales y glúteos",
                  steps: ["Párate con una mancuerna en cada mano, un pie plano y el otro un poco atrás, apoyado solo en la punta.",
                          "Con la rodilla de adelante un poco doblada, lleva la cadera atrás y baja las mancuernas pegadas a la pierna.",
                          "Baja hasta sentir el estiramiento atrás del muslo y sube apretando el glúteo.",
                          "Termina las repeticiones y cambia de lado."],
                  mistakes: "Cargar el peso en el pie de atrás. Redondear la espalda para bajar más. Doblar la rodilla como en una sentadilla.")
        case "lean-forward-hip-abduction":
            Guide(detail: "Máquina · torso inclinado al frente · abrir las piernas", focus: "Glúteos (parte alta)",
                  steps: ["Siéntate en el abductor con los cojines por fuera de las rodillas.",
                          "Despega la espalda del respaldo e inclina el torso al frente con la espalda recta; apóyate en las manijas.",
                          "Abre las piernas lo más que puedas, aprieta un segundo y cierra despacio."],
                  mistakes: "Redondear la espalda al inclinarte. Cerrar de golpe. Mover la cadera en el asiento para empujar.")
        case "glute-back-extension":
            Guide(detail: "Banco a 45° · espalda alta redonda y pies afuera · bisagra de cadera", focus: "Glúteos",
                  steps: ["Ajusta el cojín para que quede bajo la cadera, no en los muslos, y abre las puntas de los pies hacia afuera.",
                          "Mete la barbilla y redondea un poco la espalda alta; mantenla así todo el movimiento.",
                          "Baja doblándote desde la cadera y sube apretando los glúteos contra el cojín.",
                          "Para cuando el cuerpo quede en línea recta, sin arquear la espalda baja."],
                  mistakes: "Subir arqueando la espalda baja. Poner el cojín tan alto que no puedes doblar la cadera. Ir rápido y con impulso.")
        case "single-leg-box-squat":
            Guide(detail: "Peso corporal · sentarte al banco con una pierna · subir", focus: "Cuádriceps y glúteos",
                  steps: ["Párate de espaldas a un banco o cajón con un pie en el piso y la otra pierna estirada al frente.",
                          "Estira los brazos al frente y baja despacio hasta tocar el banco con la cadera.",
                          "Sin dejarte caer ni descansar, sube empujando con el pie del piso.",
                          "Termina las repeticiones y cambia de pierna."],
                  mistakes: "Dejarte caer en el banco y rebotar. Dejar que la rodilla se vaya hacia adentro. Levantar el talón al subir.")
        case "feet-elevated-glute-bridge":
            Guide(detail: "Peso corporal · pies sobre un banco · puente", focus: "Glúteos y femorales",
                  steps: ["Acuéstate boca arriba con los talones sobre un banco o cajón y las rodillas dobladas.",
                          "Empuja con los talones y sube la cadera hasta que el cuerpo quede en línea de los hombros a las rodillas.",
                          "Aprieta los glúteos arriba un segundo y baja despacio."],
                  mistakes: "Arquear la espalda baja para subir más. Empujar con las puntas. Poner los pies tan lejos que trabajan solo los femorales.")
        default:
            nil
        }
    }
}
