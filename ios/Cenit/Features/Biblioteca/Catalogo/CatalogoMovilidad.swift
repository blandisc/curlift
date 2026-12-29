import Foundation
import CenitDesign

// La biblioteca ampliada: calentar y estirar (71 ejercicios de movilidad, estiramientos y calentamientos dinámicos,
// sumados). Se miden por tiempo; el músculo es el que se estira o se moviliza. Ver `LibraryCatalog.more`.
extension LibraryCatalog {
    nonisolated static let mobility: [Extra] = [
        Extra(key: "neck-side-stretch", name: "Estiramiento lateral de cuello", nameEN: "Neck side stretch", muscle: .back, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "neck-flexion-stretch", name: "Estiramiento de cuello hacia adelante", nameEN: "Neck flexion stretch", muscle: .back, load: .bodyweight, measure: .time),
        Extra(key: "neck-rolls", name: "Rotaciones de cuello", nameEN: "Neck rolls", muscle: .back, load: .bodyweight, measure: .time),
        Extra(key: "shoulder-rolls", name: "Rotaciones de hombros", nameEN: "Shoulder rolls", muscle: .shoulders, load: .bodyweight, secondary: [.back], measure: .time),
        Extra(key: "arm-circles", name: "Rotaciones de brazos", nameEN: "Arm circles", muscle: .shoulders, load: .bodyweight, measure: .time),
        Extra(key: "arm-swings", name: "Balanceo de brazos", nameEN: "Arm swings", muscle: .chest, load: .bodyweight, secondary: [.shoulders], measure: .time),
        Extra(key: "cross-body-shoulder-stretch", name: "Estiramiento de hombro cruzado", nameEN: "Cross-body shoulder stretch", muscle: .shoulders, load: .bodyweight, secondary: [.back], measure: .time, unilateral: true),
        Extra(key: "band-dislocates", name: "Dislocaciones de hombro con banda", nameEN: "Band shoulder dislocates", muscle: .shoulders, load: .bodyweight, secondary: [.chest], measure: .time, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "wall-slide", name: "Deslizamientos en la pared", nameEN: "Wall slides", muscle: .shoulders, load: .bodyweight, secondary: [.back], measure: .time),
        Extra(key: "sleeper-stretch", name: "Estiramiento del durmiente", nameEN: "Sleeper stretch", muscle: .shoulders, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "doorway-chest-stretch", name: "Estiramiento de pecho en el marco", nameEN: "Doorway chest stretch", muscle: .chest, load: .bodyweight, secondary: [.shoulders], measure: .time, unilateral: true),
        Extra(key: "behind-back-chest-stretch", name: "Estiramiento de pecho con manos atrás", nameEN: "Behind-the-back chest stretch", muscle: .chest, load: .bodyweight, secondary: [.shoulders, .biceps], measure: .time),
        Extra(key: "overhead-triceps-stretch", name: "Estiramiento de tríceps", nameEN: "Overhead triceps stretch", muscle: .triceps, load: .bodyweight, secondary: [.shoulders], measure: .time, unilateral: true),
        Extra(key: "biceps-wall-stretch", name: "Estiramiento de bíceps en la pared", nameEN: "Wall biceps stretch", muscle: .biceps, load: .bodyweight, secondary: [.chest, .shoulders], measure: .time, unilateral: true),
        Extra(key: "wrist-flexor-stretch", name: "Estiramiento de antebrazo con la palma al frente", nameEN: "Wrist flexor stretch", muscle: .biceps, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "wrist-extensor-stretch", name: "Estiramiento de antebrazo con la palma abajo", nameEN: "Wrist extensor stretch", muscle: .biceps, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "quadruped-wrist-rocks", name: "Movilidad de muñecas en cuatro puntos", nameEN: "Quadruped wrist rocks", muscle: .biceps, load: .bodyweight, secondary: [.triceps], measure: .time),
        Extra(key: "rack-lat-stretch", name: "Estiramiento de dorsal en el rack", nameEN: "Rack lat stretch", muscle: .back, load: .bodyweight, secondary: [.shoulders], measure: .time, equipment: "Rack", equipmentEN: "Rack"),
        Extra(key: "standing-side-stretch", name: "Estiramiento lateral de pie", nameEN: "Standing side stretch", muscle: .core, load: .bodyweight, secondary: [.back], measure: .time, unilateral: true),
        Extra(key: "upper-back-stretch", name: "Estiramiento de espalda alta", nameEN: "Upper back stretch", muscle: .back, load: .bodyweight, secondary: [.shoulders], measure: .time),
        Extra(key: "child-pose", name: "Postura del niño", nameEN: "Child's pose", muscle: .back, load: .bodyweight, secondary: [.glutes, .shoulders], measure: .time),
        Extra(key: "cat-cow", name: "Gato-vaca", nameEN: "Cat-cow", muscle: .back, load: .bodyweight, secondary: [.core], measure: .time),
        Extra(key: "thread-the-needle", name: "Rotación torácica en cuatro puntos", nameEN: "Thread the needle", muscle: .back, load: .bodyweight, secondary: [.shoulders], measure: .time, unilateral: true),
        Extra(key: "open-book", name: "Libro abierto", nameEN: "Open book stretch", muscle: .back, load: .bodyweight, secondary: [.chest], measure: .time, unilateral: true),
        Extra(key: "seated-spinal-twist", name: "Torsión de columna sentado", nameEN: "Seated spinal twist", muscle: .back, load: .bodyweight, secondary: [.glutes, .core], measure: .time, unilateral: true),
        Extra(key: "lying-spinal-twist", name: "Torsión de espalda acostado", nameEN: "Lying spinal twist", muscle: .back, load: .bodyweight, secondary: [.glutes], measure: .time, unilateral: true),
        Extra(key: "knee-to-chest-stretch", name: "Rodilla al pecho acostado", nameEN: "Knee to chest stretch", muscle: .back, load: .bodyweight, secondary: [.glutes], measure: .time, unilateral: true),
        Extra(key: "cobra-stretch", name: "Estiramiento de abdomen en cobra", nameEN: "Cobra stretch", muscle: .core, load: .bodyweight, secondary: [.back], measure: .time),
        Extra(key: "bench-thoracic-stretch", name: "Estiramiento de dorsal en banco", nameEN: "Bench thoracic stretch", muscle: .back, load: .bodyweight, secondary: [.shoulders, .triceps], measure: .time, equipment: "Banco", equipmentEN: "Bench"),
        Extra(key: "foam-roller-thoracic-extension", name: "Movilidad torácica en rodillo", nameEN: "Foam roller thoracic extension", muscle: .back, load: .bodyweight, measure: .time, equipment: "Rodillo de espuma", equipmentEN: "Foam roller"),
        Extra(key: "standing-torso-rotation", name: "Rotaciones de tronco de pie", nameEN: "Standing torso rotations", muscle: .core, load: .bodyweight, secondary: [.back], measure: .time),
        Extra(key: "standing-windmill", name: "Molino de pie", nameEN: "Standing toe-touch windmills", muscle: .core, load: .bodyweight, secondary: [.legs, .back], measure: .time),
        Extra(key: "scorpion-stretch", name: "Escorpión boca abajo", nameEN: "Scorpion stretch", muscle: .back, load: .bodyweight, secondary: [.glutes, .core], measure: .time, unilateral: true),
        Extra(key: "kneeling-hip-flexor-stretch", name: "Estiramiento de flexor de cadera de rodillas", nameEN: "Kneeling hip flexor stretch", muscle: .legs, load: .bodyweight, secondary: [.glutes, .core], measure: .time, unilateral: true),
        Extra(key: "pigeon-stretch", name: "Estiramiento de paloma", nameEN: "Pigeon stretch", muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .time, unilateral: true),
        Extra(key: "figure-four-stretch", name: "Estiramiento de glúteo acostado", nameEN: "Lying figure-four stretch", muscle: .glutes, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "seated-glute-stretch", name: "Estiramiento de glúteo sentado", nameEN: "Seated glute stretch", muscle: .glutes, load: .bodyweight, measure: .time, unilateral: true, equipment: "Banco", equipmentEN: "Bench"),
        Extra(key: "standing-figure-four-stretch", name: "Estiramiento de glúteo de pie", nameEN: "Standing figure-four stretch", muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .time, unilateral: true),
        Extra(key: "hip-90-90", name: "Movilidad de cadera 90/90", nameEN: "90/90 hip stretch", muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .time, unilateral: true),
        Extra(key: "standing-hip-opener", name: "Apertura de cadera de pie", nameEN: "Standing hip opener", muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .time, unilateral: true),
        Extra(key: "standing-knee-hug", name: "Rodilla al pecho de pie", nameEN: "Standing knee hug", muscle: .glutes, load: .bodyweight, measure: .time),
        Extra(key: "it-band-stretch", name: "Estiramiento de banda iliotibial de pie", nameEN: "Standing IT band stretch", muscle: .legs, load: .bodyweight, secondary: [.glutes, .core], measure: .time, unilateral: true),
        Extra(key: "standing-quad-stretch", name: "Estiramiento de cuádriceps de pie", nameEN: "Standing quad stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "kneeling-quad-stretch", name: "Estiramiento de cuádriceps de rodillas", nameEN: "Kneeling quad stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "side-lying-quad-stretch", name: "Estiramiento de cuádriceps acostado de lado", nameEN: "Side-lying quad stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "couch-stretch", name: "Estiramiento de cuádriceps en banco", nameEN: "Couch stretch", muscle: .legs, load: .bodyweight, secondary: [.core], measure: .time, unilateral: true, equipment: "Banco", equipmentEN: "Bench"),
        Extra(key: "standing-hamstring-stretch", name: "Estiramiento de femoral con el pie en banco", nameEN: "Elevated hamstring stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true, equipment: "Banco", equipmentEN: "Bench"),
        Extra(key: "seated-hamstring-stretch", name: "Estiramiento de femoral sentado", nameEN: "Seated hamstring stretch", muscle: .legs, load: .bodyweight, secondary: [.back], measure: .time),
        Extra(key: "band-hamstring-stretch", name: "Estiramiento de femoral acostado con banda", nameEN: "Lying band hamstring stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "half-kneeling-hamstring-stretch", name: "Estiramiento de femoral de rodillas", nameEN: "Half-kneeling hamstring stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "butterfly-stretch", name: "Estiramiento de mariposa", nameEN: "Butterfly stretch", muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .time),
        Extra(key: "frog-stretch", name: "Estiramiento de rana", nameEN: "Frog stretch", muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .time),
        Extra(key: "standing-adductor-stretch", name: "Estiramiento de aductor de pie", nameEN: "Standing adductor stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "straddle-stretch", name: "Estiramiento de aductores sentado", nameEN: "Seated straddle stretch", muscle: .legs, load: .bodyweight, secondary: [.back], measure: .time),
        Extra(key: "adductor-rock-back", name: "Estiramiento de aductor en cuatro puntos", nameEN: "Adductor rock back", muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .time, unilateral: true),
        Extra(key: "wall-calf-stretch", name: "Estiramiento de pantorrilla en la pared", nameEN: "Wall calf stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "wall-soleus-stretch", name: "Estiramiento de sóleo en la pared", nameEN: "Wall soleus stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "step-calf-stretch", name: "Estiramiento de pantorrilla en escalón", nameEN: "Step calf stretch", muscle: .legs, load: .bodyweight, measure: .time, equipment: "Escalón", equipmentEN: "Step"),
        Extra(key: "band-calf-stretch", name: "Estiramiento de pantorrilla sentado con banda", nameEN: "Seated band calf stretch", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "ankle-mobility", name: "Movilidad de tobillo de rodillas", nameEN: "Half-kneeling ankle mobility", muscle: .legs, load: .bodyweight, measure: .time, unilateral: true),
        Extra(key: "kneeling-shin-stretch", name: "Estiramiento de tibial de rodillas", nameEN: "Kneeling shin stretch", muscle: .legs, load: .bodyweight, measure: .time),
        Extra(key: "worlds-greatest-stretch", name: "El mejor estiramiento del mundo", nameEN: "World's greatest stretch", muscle: .legs, load: .bodyweight, secondary: [.glutes, .back], measure: .time, unilateral: true),
        Extra(key: "spiderman-lunge", name: "Zancadas Spiderman", nameEN: "Spiderman lunges", muscle: .legs, load: .bodyweight, secondary: [.glutes, .core], measure: .time),
        Extra(key: "lunge-with-twist", name: "Zancadas con giro", nameEN: "Lunges with twist", muscle: .legs, load: .bodyweight, secondary: [.core, .glutes], measure: .time),
        Extra(key: "inchworm", name: "Caminata de gusano", nameEN: "Inchworm", muscle: .core, load: .bodyweight, secondary: [.legs, .shoulders], measure: .time),
        Extra(key: "downward-dog", name: "Perro boca abajo", nameEN: "Downward dog", muscle: .legs, load: .bodyweight, secondary: [.shoulders, .back], measure: .time),
        Extra(key: "leg-swing-front", name: "Balanceo de pierna al frente", nameEN: "Front leg swings", muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .time, unilateral: true),
        Extra(key: "leg-swing-side", name: "Balanceo de pierna lateral", nameEN: "Side leg swings", muscle: .glutes, load: .bodyweight, secondary: [.legs], measure: .time, unilateral: true),
        Extra(key: "frankenstein-walk", name: "Patadas al frente caminando", nameEN: "Frankenstein walk", muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .time),
        Extra(key: "deep-squat-hold", name: "Sentadilla profunda sostenida", nameEN: "Deep squat hold", muscle: .legs, load: .bodyweight, secondary: [.glutes], measure: .time),
        Extra(key: "carioca", name: "Carioca", nameEN: "Carioca", muscle: .legs, load: .bodyweight, secondary: [.cardio, .glutes], measure: .time),
    ]

    static func mobilityGuide(_ key: String) -> Guide? {
        switch key {
        case "neck-side-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Cuello y trapecio",
                  steps: ["De pie o sentado, con los hombros abajo y relajados.",
                          "Inclina la cabeza hacia un lado, llevando la oreja hacia el hombro.",
                          "Apoya la mano de ese lado sobre la cabeza y deja que su peso estire, sin jalar."],
                  mistakes: "Subir el hombro hacia la oreja. Jalar la cabeza con fuerza. Girar la cara en lugar de inclinarla.")
        case "neck-flexion-stretch":
            Guide(detail: "Peso corporal · de pie · por tiempo", focus: "Nuca y espalda alta",
                  steps: ["De pie o sentado, entrelaza las manos detrás de la cabeza.",
                          "Baja la barbilla hacia el pecho.",
                          "Deja que el peso de los brazos aumente el estiramiento, sin jalar."],
                  mistakes: "Jalar la cabeza con los brazos. Encorvar toda la espalda. Aguantar la respiración.")
        case "neck-rolls":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Cuello",
                  steps: ["De pie con las manos en la cintura y los hombros relajados.",
                          "Baja la barbilla al pecho y lleva la cabeza en medio círculo de un hombro al otro.",
                          "Hazlo despacio y cambia de sentido a la mitad del tiempo."],
                  mistakes: "Ir rápido. Echar la cabeza muy atrás. Subir los hombros.")
        case "shoulder-rolls":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Hombros y trapecio",
                  steps: ["De pie con los brazos sueltos a los lados.",
                          "Sube los hombros hacia las orejas, llévalos atrás y bájalos en un círculo amplio.",
                          "Haz la mitad del tiempo hacia atrás y la otra mitad hacia adelante."],
                  mistakes: "Hacer círculos chiquitos. Mover la cabeza. Doblar los codos.")
        case "arm-circles":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Hombros",
                  steps: ["De pie, abre los brazos a los lados a la altura de los hombros.",
                          "Haz círculos con los brazos estirados, de chicos a grandes.",
                          "A la mitad del tiempo cambia de sentido."],
                  mistakes: "Bajar los brazos al cansarte. Arquear la espalda baja. Ir tan rápido que se pierde el control.")
        case "arm-swings":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Pecho y hombros",
                  steps: ["De pie, abre los brazos a los lados a la altura del pecho.",
                          "Crúzalos al frente como si te abrazaras.",
                          "Ábrelos de nuevo hacia atrás, sintiendo el pecho, y alterna qué brazo queda arriba."],
                  mistakes: "Arquear la espalda al abrir. Ir con brusquedad. Bajar los brazos.")
        case "cross-body-shoulder-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Hombro, parte de atrás",
                  steps: ["De pie, lleva un brazo estirado cruzando el pecho.",
                          "Con la otra mano, sujétalo arriba del codo.",
                          "Acércalo al pecho sin girar el tronco y mantén."],
                  mistakes: "Subir el hombro. Jalar del codo o la muñeca. Girar el tronco.")
        case "band-dislocates":
            Guide(detail: "Banda · de pie · por tiempo", focus: "Hombros y pecho",
                  steps: ["De pie, toma la banda con los brazos estirados y las manos bien separadas frente a la cadera.",
                          "Sube los brazos por encima de la cabeza hasta llevarlos detrás de la espalda.",
                          "Regresa por el mismo camino; acerca las manos solo si el movimiento sale limpio."],
                  mistakes: "Doblar los codos. Arquear la espalda baja para pasar. Agarrar tan cerrado que duele.")
        case "wall-slide":
            Guide(detail: "Pared · de pie · por tiempo", focus: "Hombros y espalda alta",
                  steps: ["Párate con la espalda, la cabeza y la cadera contra la pared.",
                          "Pon los brazos en W, con los codos y el dorso de las manos tocando la pared.",
                          "Desliza los brazos hacia arriba hasta una Y sin despegarlos y baja despacio."],
                  mistakes: "Despegar la espalda baja. Separar los codos de la pared. Subir los hombros a las orejas.")
        case "sleeper-stretch":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Hombro, rotación interna",
                  steps: ["Acuéstate de lado sobre el hombro que vas a estirar.",
                          "Pon el brazo de abajo al frente a la altura del hombro, con el codo a 90° y la mano hacia arriba.",
                          "Con la otra mano baja suave el antebrazo hacia el piso y mantén."],
                  mistakes: "Empujar hasta que duela. Rodar el cuerpo hacia atrás. Dejar el codo más arriba del hombro.")
        case "doorway-chest-stretch":
            Guide(detail: "Poste o pared · de pie · un lado y otro", focus: "Pecho y hombro, parte del frente",
                  steps: ["Párate junto a un marco de puerta o un poste del rack.",
                          "Apoya el antebrazo con el codo a la altura del hombro, doblado a 90°.",
                          "Da un paso al frente y gira un poco el pecho hacia el otro lado hasta sentir el estiramiento."],
                  mistakes: "Arquear la espalda baja. Subir el codo arriba del hombro. Forzar hasta sentir pinchazo en el hombro.")
        case "behind-back-chest-stretch":
            Guide(detail: "Peso corporal · de pie · por tiempo", focus: "Pecho y hombros",
                  steps: ["De pie, entrelaza las manos detrás de la espalda.",
                          "Estira los brazos y junta los omóplatos.",
                          "Sube las manos lejos de la espalda con el pecho arriba y mantén."],
                  mistakes: "Inclinarse al frente. Subir los hombros. Doblar los codos.")
        case "overhead-triceps-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Tríceps",
                  steps: ["De pie, sube un brazo y dobla el codo para llevar la mano detrás de la nuca.",
                          "Con la otra mano, empuja suave el codo hacia atrás y hacia la cabeza.",
                          "Mantén con el tronco derecho."],
                  mistakes: "Arquear la espalda. Agachar la cabeza para dejar pasar el brazo. Empujar de golpe.")
        case "biceps-wall-stretch":
            Guide(detail: "Pared · de pie · un lado y otro", focus: "Bíceps y pecho",
                  steps: ["Párate de lado a una pared y apoya la palma atrás, a la altura del hombro, con el brazo estirado.",
                          "Gira despacio el cuerpo hacia el otro lado.",
                          "Para cuando sientas el estiramiento en el bíceps y mantén."],
                  mistakes: "Doblar el codo. Girar tanto que molesta el hombro. Subir el hombro.")
        case "wrist-flexor-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Antebrazo, flexores de la muñeca",
                  steps: ["Estira un brazo al frente con la palma hacia adelante y los dedos hacia arriba.",
                          "Con la otra mano, jala suave los dedos hacia ti.",
                          "Mantén el codo estirado."],
                  mistakes: "Doblar el codo. Jalar con fuerza. Subir el hombro.")
        case "wrist-extensor-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Antebrazo, extensores de la muñeca",
                  steps: ["Estira un brazo al frente con la palma hacia abajo.",
                          "Dobla la muñeca para que los dedos apunten al piso.",
                          "Con la otra mano, empuja suave el dorso de la mano hacia ti y mantén."],
                  mistakes: "Doblar el codo. Cerrar el puño con fuerza. Jalar de golpe.")
        case "quadruped-wrist-rocks":
            Guide(detail: "Peso corporal · en cuatro puntos · por tiempo", focus: "Muñecas y antebrazos",
                  steps: ["En cuatro puntos, con las manos bajo los hombros y los dedos bien abiertos.",
                          "Lleva el peso hacia adelante, pasando los hombros por delante de las manos.",
                          "Regresa hacia atrás y repite con ritmo suave; puedes girar los dedos hacia los lados o hacia ti."],
                  mistakes: "Despegar las palmas. Ir más allá de lo que aguanta la muñeca. Doblar los codos.")
        case "rack-lat-stretch":
            Guide(detail: "Rack o poste · de pie · por tiempo", focus: "Dorsales",
                  steps: ["Toma un poste del rack con las dos manos a la altura de la cadera.",
                          "Camina hacia atrás y lleva la cadera atrás, con los brazos estirados.",
                          "Deja caer el pecho entre los brazos y mantén; jala un poco más hacia un lado para cada dorsal."],
                  mistakes: "Doblar los codos. Redondear la espalda baja. Subir los hombros a las orejas.")
        case "standing-side-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Oblicuos y dorsal",
                  steps: ["De pie con los pies a lo ancho de la cadera, sube los brazos sobre la cabeza.",
                          "Inclina el tronco hacia un lado sin echarte para adelante ni para atrás.",
                          "Mantén y cambia de lado."],
                  mistakes: "Girar el tronco. Sacar la cadera de más. Doblar las rodillas.")
        case "upper-back-stretch":
            Guide(detail: "Peso corporal · de pie · por tiempo", focus: "Espalda alta y romboides",
                  steps: ["De pie, entrelaza las manos al frente con los brazos estirados.",
                          "Empuja las manos lejos y redondea la espalda alta, separando los omóplatos.",
                          "Baja la barbilla y mantén."],
                  mistakes: "Redondear la espalda baja en lugar de la alta. Subir los hombros. Doblar los codos.")
        case "child-pose":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Espalda baja, dorsales y cadera",
                  steps: ["En cuatro puntos, abre un poco las rodillas y junta los dedos gordos de los pies.",
                          "Lleva la cadera hacia los talones y baja el pecho hacia el piso.",
                          "Estira los brazos al frente, apoya la frente y respira hondo."],
                  mistakes: "Quedarse con la cadera alta. Encoger los hombros. Aguantar la respiración.")
        case "cat-cow":
            Guide(detail: "Peso corporal · en cuatro puntos · por tiempo", focus: "Columna",
                  steps: ["En cuatro puntos, con las manos bajo los hombros y las rodillas bajo la cadera.",
                          "Redondea toda la espalda hacia el techo y baja la cabeza (gato).",
                          "Luego hunde la espalda, saca el pecho y mira al frente (vaca); alterna despacio con la respiración."],
                  mistakes: "Mover solo el cuello. Ir rápido. Doblar los codos.")
        case "thread-the-needle":
            Guide(detail: "Peso corporal · en cuatro puntos · un lado y otro", focus: "Espalda alta, rotación",
                  steps: ["En cuatro puntos, sube un brazo hacia el techo girando el pecho hacia ese lado.",
                          "Baja ese brazo y pásalo por debajo del otro, hasta apoyar el hombro y la sien.",
                          "Alterna arriba y abajo despacio y cambia de lado."],
                  mistakes: "Mover la cadera en lugar del pecho. Ir rápido. Dejar que se doble el brazo de apoyo.")
        case "open-book":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Espalda alta y pecho",
                  steps: ["Acuéstate de lado con las rodillas dobladas al frente y los brazos estirados juntos.",
                          "Abre el brazo de arriba como un libro, girando el pecho hasta llevarlo al otro lado.",
                          "Sigue la mano con la mirada, mantén las rodillas juntas y regresa despacio."],
                  mistakes: "Separar las rodillas. Abrir solo el brazo sin girar el pecho. Forzar el hombro.")
        case "seated-spinal-twist":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Espalda y glúteo",
                  steps: ["Sentado en el piso, estira una pierna y cruza la otra por encima, con el pie junto a la rodilla.",
                          "Pon el codo contrario por fuera de la rodilla doblada y la otra mano en el piso detrás de ti.",
                          "Crece desde la cabeza y gira el tronco hacia la rodilla; mantén."],
                  mistakes: "Encorvar la espalda. Girar solo el cuello. Despegar el glúteo del piso.")
        case "lying-spinal-twist":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Espalda baja y cadera",
                  steps: ["Acostado boca arriba, abre los brazos en cruz y dobla las rodillas.",
                          "Deja caer las dos rodillas hacia un lado.",
                          "Mantén los hombros en el piso, respira y cambia de lado."],
                  mistakes: "Despegar el hombro contrario. Forzar las rodillas hasta el piso. Aguantar la respiración.")
        case "knee-to-chest-stretch":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Espalda baja y glúteo",
                  steps: ["Acostado boca arriba con las piernas estiradas.",
                          "Dobla una rodilla y abrázala con las dos manos.",
                          "Llévala hacia el pecho con la espalda baja pegada al piso; mantén y cambia."],
                  mistakes: "Despegar la cabeza del piso. Doblar la pierna de abajo. Jalar de la espinilla con fuerza.")
        case "cobra-stretch":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Abdomen y flexores de cadera",
                  steps: ["Acostado boca abajo, pon las manos en el piso a los lados del pecho.",
                          "Empuja con las manos y sube el pecho, dejando la cadera en el piso.",
                          "Baja los hombros lejos de las orejas y mantén."],
                  mistakes: "Despegar la cadera. Subir los hombros a las orejas. Echar la cabeza hacia atrás.")
        case "bench-thoracic-stretch":
            Guide(detail: "Banco · de rodillas · por tiempo", focus: "Espalda alta, dorsales y tríceps",
                  steps: ["De rodillas frente a un banco, apoya los codos en la orilla con las manos detrás de la nuca.",
                          "Lleva la cadera hacia atrás.",
                          "Deja caer el pecho hacia el piso entre los brazos y mantén."],
                  mistakes: "Arquear la espalda baja en lugar de la alta. Separar los codos. Subir los hombros.")
        case "foam-roller-thoracic-extension":
            Guide(detail: "Rodillo de espuma · en el piso · por tiempo", focus: "Espalda alta",
                  steps: ["Acuéstate con el rodillo atravesado bajo la espalda alta, las rodillas dobladas y las manos en la nuca.",
                          "Deja caer la espalda alta hacia atrás sobre el rodillo, con la cadera en el piso.",
                          "Regresa y mueve el rodillo un poco más arriba o abajo; no lo pases a la espalda baja."],
                  mistakes: "Ponerlo en la espalda baja. Jalar el cuello con las manos. Despegar la cadera.")
        case "standing-torso-rotation":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Oblicuos y espalda",
                  steps: ["De pie, con los pies un poco más abiertos que la cadera y los brazos doblados a la altura del pecho.",
                          "Gira el tronco hacia un lado dejando que la cadera acompañe un poco.",
                          "Gira al otro lado con ritmo suave y controlado."],
                  mistakes: "Girar a latigazos. Mover solo los brazos. Bloquear las rodillas.")
        case "standing-windmill":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Femorales, espalda y oblicuos",
                  steps: ["De pie con los pies muy abiertos y los brazos abiertos en cruz.",
                          "Dobla la cadera y gira para tocar el pie contrario con la mano, con el otro brazo hacia el techo.",
                          "Sube y alterna de lado."],
                  mistakes: "Redondear de más la espalda. Doblar mucho las rodillas. Ir a latigazos.")
        case "scorpion-stretch":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Flexores de cadera, espalda baja y glúteo",
                  steps: ["Acostado boca abajo con los brazos abiertos en cruz.",
                          "Dobla una rodilla y llévala por encima de la otra pierna, buscando con el pie la mano contraria.",
                          "Regresa despacio y alterna, con el pecho cerca del piso."],
                  mistakes: "Despegar el pecho y los hombros. Lanzar la pierna de golpe. Forzar la espalda baja.")
        case "kneeling-hip-flexor-stretch":
            Guide(detail: "Peso corporal · con una rodilla en el piso · un lado y otro", focus: "Flexores de cadera y psoas",
                  steps: ["Con una rodilla en el piso y el otro pie al frente, ambas rodillas a 90°.",
                          "Aprieta el glúteo de la pierna de atrás y mete un poco la cadera.",
                          "Lleva la cadera al frente y sube el brazo de ese lado; mantén."],
                  mistakes: "Arquear la espalda baja. Dejar flojo el glúteo. Pasar la rodilla de adelante muy por delante del pie.")
        case "pigeon-stretch":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Glúteo y rotadores de la cadera",
                  steps: ["Desde cuatro puntos, lleva una rodilla al frente y apoya esa espinilla atravesada en el piso.",
                          "Estira la otra pierna hacia atrás, con la cadera mirando al frente.",
                          "Baja el pecho sobre la pierna de adelante hasta donde puedas y mantén."],
                  mistakes: "Dejar caer la cadera hacia un lado. Forzar la rodilla de adelante si molesta. Aguantar la respiración.")
        case "figure-four-stretch":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Glúteo y piriforme",
                  steps: ["Acostado boca arriba con las rodillas dobladas, cruza un tobillo sobre la rodilla contraria.",
                          "Sube la pierna de abajo y toma ese muslo por detrás con las dos manos.",
                          "Jala hacia el pecho hasta sentirlo en el glúteo de la pierna cruzada; mantén."],
                  mistakes: "Despegar la cabeza y los hombros. Torcer la cadera. Jalar del pie cruzado.")
        case "seated-glute-stretch":
            Guide(detail: "Banco · un lado y otro · por tiempo", focus: "Glúteo y piriforme",
                  steps: ["Sentado en un banco, cruza un tobillo sobre la rodilla contraria.",
                          "Pon una mano sobre la rodilla cruzada y la otra sobre el tobillo.",
                          "Con la espalda derecha, inclínate al frente desde la cadera y mantén."],
                  mistakes: "Encorvar la espalda. Empujar la rodilla con fuerza. Despegar el glúteo del banco.")
        case "standing-figure-four-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Glúteo y equilibrio",
                  steps: ["De pie, cruza un tobillo sobre la rodilla contraria.",
                          "Dobla la rodilla de apoyo y lleva la cadera atrás, como sentándote.",
                          "Estira los brazos al frente para equilibrarte y mantén; usa un apoyo si lo necesitas."],
                  mistakes: "Encorvar la espalda. Meter la rodilla de apoyo hacia adentro. Bajar tanto que pierdes el equilibrio.")
        case "hip-90-90":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Cadera, rotación interna y externa",
                  steps: ["Sentado en el piso, una pierna al frente y la otra al lado, las dos rodillas dobladas a 90°.",
                          "Con la espalda derecha, inclínate sobre la espinilla de adelante y mantén.",
                          "Gira las rodillas al otro lado sin usar las manos si puedes y repite."],
                  mistakes: "Encorvar la espalda al inclinarte. Despegar el glúteo de adelante. Forzar la rodilla de atrás.")
        case "standing-hip-opener":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Cadera",
                  steps: ["De pie en una pierna, sube la otra rodilla al frente a la altura de la cadera.",
                          "Abre la rodilla hacia el lado como si abrieras una puerta.",
                          "Baja el pie y repite; a la mitad haz el camino al revés, de afuera hacia adentro."],
                  mistakes: "Inclinar el tronco. Girar la pierna de apoyo. Ir muy rápido.")
        case "standing-knee-hug":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Glúteo y cadera",
                  steps: ["De pie, sube una rodilla y abrázala con las dos manos.",
                          "Llévala al pecho y sube en la punta del pie de apoyo.",
                          "Baja, da un paso y repite con la otra pierna."],
                  mistakes: "Encorvarse para alcanzar la rodilla. Perder el equilibrio por ir rápido. Doblar la pierna de apoyo.")
        case "it-band-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Cadera por fuera y banda iliotibial",
                  steps: ["De pie, cruza una pierna por detrás de la otra.",
                          "Sube el brazo del lado de la pierna de atrás.",
                          "Empuja la cadera hacia afuera e inclina el tronco al otro lado; mantén."],
                  mistakes: "Girar el tronco. Doblar la rodilla de atrás. Inclinarse al frente.")
        case "standing-quad-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Cuádriceps",
                  steps: ["De pie en una pierna, dobla la otra y toma el empeine con la mano del mismo lado.",
                          "Junta las rodillas y lleva el talón hacia el glúteo.",
                          "Aprieta el glúteo, mete un poco la cadera y mantén; apóyate si lo necesitas."],
                  mistakes: "Separar la rodilla hacia afuera o adelante. Arquear la espalda. Inclinarse al frente.")
        case "kneeling-quad-stretch":
            Guide(detail: "Peso corporal · con una rodilla en el piso · un lado y otro", focus: "Cuádriceps y flexores de cadera",
                  steps: ["Con una rodilla en el piso (sobre un tapete) y el otro pie al frente.",
                          "Toma el pie de atrás con la mano del mismo lado y súbelo hacia el glúteo.",
                          "Mantén el tronco derecho, aprieta el glúteo y mantén."],
                  mistakes: "Arquear la espalda baja. Echar el tronco al frente. Apoyar la rodilla en el piso duro sin tapete.")
        case "side-lying-quad-stretch":
            Guide(detail: "Peso corporal · en el piso · un lado y otro", focus: "Cuádriceps",
                  steps: ["Acostado de lado, dobla un poco la pierna de abajo para estar estable.",
                          "Dobla la rodilla de arriba y toma el empeine con la mano de arriba.",
                          "Lleva el talón al glúteo con la cadera un poco al frente y mantén."],
                  mistakes: "Llevar la rodilla hacia el pecho. Arquear la espalda. Rodar hacia atrás.")
        case "couch-stretch":
            Guide(detail: "Banco · un lado y otro · por tiempo", focus: "Cuádriceps y flexores de cadera",
                  steps: ["De espaldas a un banco, apoya una rodilla en el piso (en un tapete) y el empeine de esa pierna en el banco.",
                          "Pon el otro pie al frente.",
                          "Sube el tronco poco a poco hasta quedar derecho, apretando el glúteo de atrás; mantén."],
                  mistakes: "Arquear la espalda baja. Subir de golpe. Dejar flojo el glúteo.")
        case "standing-hamstring-stretch":
            Guide(detail: "Banco · un lado y otro · por tiempo", focus: "Femorales",
                  steps: ["Pon el talón en un banco con la pierna estirada y la punta hacia arriba.",
                          "Con la espalda derecha, inclínate desde la cadera hacia la pierna.",
                          "Para cuando sientas el estiramiento detrás del muslo y mantén."],
                  mistakes: "Redondear la espalda para llegar más lejos. Doblar la rodilla de arriba. Usar un banco muy alto.")
        case "seated-hamstring-stretch":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Femorales y espalda baja",
                  steps: ["Sentado en el piso con las piernas estiradas y juntas.",
                          "Con la espalda larga, inclínate desde la cadera hacia los pies.",
                          "Lleva las manos a las espinillas o a los pies, sin forzar, y mantén."],
                  mistakes: "Doblar las rodillas. Rebotar. Jalar con los brazos redondeando la espalda.")
        case "band-hamstring-stretch":
            Guide(detail: "Banda · en el piso · un lado y otro", focus: "Femorales y pantorrilla",
                  steps: ["Acostado boca arriba, pasa la banda por la planta de un pie.",
                          "Sube esa pierna estirada sujetando la banda con las dos manos.",
                          "Jala suave hasta sentir el estiramiento, con la otra pierna en el piso; mantén."],
                  mistakes: "Doblar la rodilla de arriba. Despegar la cadera. Subir la pierna de abajo.")
        case "half-kneeling-hamstring-stretch":
            Guide(detail: "Peso corporal · con una rodilla en el piso · un lado y otro", focus: "Femorales",
                  steps: ["Con una rodilla en el piso y el otro pie al frente.",
                          "Lleva la cadera hacia atrás y estira la pierna de adelante con la punta hacia arriba.",
                          "Con la espalda derecha, inclínate sobre esa pierna y mantén."],
                  mistakes: "Redondear la espalda. Doblar la rodilla de adelante. Dejar caer la cabeza.")
        case "butterfly-stretch":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Aductores",
                  steps: ["Sentado en el piso, junta las plantas de los pies y deja caer las rodillas a los lados.",
                          "Toma los pies con las manos y acércalos un poco hacia ti.",
                          "Con la espalda derecha, inclínate al frente desde la cadera y mantén."],
                  mistakes: "Empujar las rodillas con fuerza. Encorvar la espalda. Rebotar las piernas.")
        case "frog-stretch":
            Guide(detail: "Peso corporal · en cuatro puntos · por tiempo", focus: "Aductores y cadera",
                  steps: ["En cuatro puntos sobre los antebrazos, abre las rodillas lo más que puedas.",
                          "Pon las espinillas paralelas, con los tobillos alineados con las rodillas.",
                          "Lleva la cadera hacia atrás despacio y mantén."],
                  mistakes: "Arquear la espalda baja. Abrir de más y sentir dolor en la rodilla. Ir de golpe.")
        case "standing-adductor-stretch":
            Guide(detail: "Peso corporal · de pie · un lado y otro", focus: "Aductores",
                  steps: ["De pie con los pies muy abiertos y las puntas un poco afuera.",
                          "Dobla una rodilla y lleva la cadera hacia ese lado.",
                          "Deja la otra pierna estirada con el pie plano y mantén; cambia de lado."],
                  mistakes: "Meter la rodilla doblada hacia adentro. Despegar el pie de la pierna estirada. Encorvar la espalda.")
        case "straddle-stretch":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Aductores y femorales",
                  steps: ["Sentado en el piso, abre las piernas estiradas hasta donde estés cómodo.",
                          "Pon las manos en el piso al frente, con las puntas de los pies hacia arriba.",
                          "Camina con las manos al frente, con la espalda larga, y mantén."],
                  mistakes: "Doblar las rodillas. Rodar las piernas hacia adentro. Redondear la espalda para bajar más.")
        case "adductor-rock-back":
            Guide(detail: "Peso corporal · en cuatro puntos · un lado y otro", focus: "Aductores",
                  steps: ["En cuatro puntos, estira una pierna hacia el lado con el pie plano en el piso.",
                          "Con la espalda neutra, lleva la cadera hacia atrás, hacia el talón de la rodilla apoyada.",
                          "Regresa y repite con ritmo suave; cambia de lado."],
                  mistakes: "Redondear la espalda. Doblar la pierna estirada. Ir más atrás de lo que aguanta la cadera.")
        case "wall-calf-stretch":
            Guide(detail: "Pared · de pie · un lado y otro", focus: "Pantorrilla (gemelos)",
                  steps: ["Frente a la pared, apoya las manos y da un paso atrás con una pierna.",
                          "Deja la pierna de atrás estirada con el talón en el piso y la punta al frente.",
                          "Lleva la cadera hacia la pared doblando la rodilla de adelante; mantén."],
                  mistakes: "Despegar el talón de atrás. Girar el pie hacia afuera. Doblar la rodilla de atrás.")
        case "wall-soleus-stretch":
            Guide(detail: "Pared · de pie · un lado y otro", focus: "Pantorrilla baja (sóleo) y tobillo",
                  steps: ["Frente a la pared, con un pie atrás a un paso corto.",
                          "Dobla las dos rodillas sin despegar el talón de atrás.",
                          "Baja la cadera hasta sentirlo abajo de la pantorrilla y mantén."],
                  mistakes: "Despegar el talón. Dejar la pierna de atrás estirada (eso es el de gemelos). Dar un paso muy largo.")
        case "step-calf-stretch":
            Guide(detail: "Escalón · de pie · por tiempo", focus: "Pantorrillas",
                  steps: ["Párate con las puntas de los pies en la orilla de un escalón y sujétate de algo.",
                          "Baja los talones despacio por debajo del escalón.",
                          "Mantén abajo con las rodillas estiradas."],
                  mistakes: "Rebotar. Doblar las rodillas. Soltarse del apoyo.")
        case "band-calf-stretch":
            Guide(detail: "Banda · en el piso · un lado y otro", focus: "Pantorrilla",
                  steps: ["Sentado en el piso, estira una pierna y pasa la banda por la planta del pie.",
                          "Con la espalda derecha, jala la banda para llevar la punta del pie hacia ti.",
                          "Mantén con la rodilla estirada."],
                  mistakes: "Doblar la rodilla. Encorvar la espalda. Jalar de golpe.")
        case "ankle-mobility":
            Guide(detail: "Peso corporal · con una rodilla en el piso · un lado y otro", focus: "Tobillo y pantorrilla",
                  steps: ["Con una rodilla en el piso y el otro pie plano al frente.",
                          "Lleva la rodilla de adelante hacia el frente, por encima de los dedos, sin despegar el talón.",
                          "Regresa y repite con ritmo suave; cambia de lado."],
                  mistakes: "Despegar el talón. Dejar que la rodilla se vaya hacia adentro. Ir de golpe.")
        case "kneeling-shin-stretch":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Espinilla y tobillo",
                  steps: ["De rodillas en un tapete, con los empeines planos en el piso.",
                          "Siéntate sobre los talones.",
                          "Pon las manos atrás en el piso y sube un poco las rodillas; mantén."],
                  mistakes: "Forzar si duelen las rodillas. Abrir los pies hacia afuera. Arquear la espalda baja.")
        case "worlds-greatest-stretch":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Cadera, femorales y espalda alta",
                  steps: ["Da una zancada larga y apoya en el piso la mano contraria a la pierna de adelante.",
                          "Baja el codo del mismo lado hacia el empeine de adelante.",
                          "Gira el pecho y sube ese brazo hacia el techo; regresa y cambia de lado."],
                  mistakes: "Dejar caer la rodilla de atrás. Girar solo el brazo. Ir a latigazos.")
        case "spiderman-lunge":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Cadera y aductores",
                  steps: ["En plancha alta, con las manos bajo los hombros.",
                          "Lleva un pie junto a la mano de ese lado, por fuera.",
                          "Baja la cadera un poco, regresa a la plancha y cambia de pierna."],
                  mistakes: "Subir la cadera. Dejar el pie lejos de la mano. Doblar los codos.")
        case "lunge-with-twist":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Cadera y tronco",
                  steps: ["De pie con los brazos estirados al frente.",
                          "Da una zancada al frente y gira el tronco hacia la pierna de adelante.",
                          "Regresa al centro, levántate y alterna de pierna."],
                  mistakes: "Girar la rodilla junto con el tronco. Golpear la rodilla de atrás contra el piso. Girar de golpe.")
        case "inchworm":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Femorales, hombros y abdomen",
                  steps: ["De pie, dobla la cadera y pon las manos en el piso cerca de los pies.",
                          "Camina con las manos al frente hasta quedar en plancha alta.",
                          "Camina con los pies hacia las manos con las piernas lo más rectas que puedas y repite."],
                  mistakes: "Dejar caer la cadera en la plancha. Doblar mucho las rodillas. Ir rápido.")
        case "downward-dog":
            Guide(detail: "Peso corporal · en el piso · por tiempo", focus: "Pantorrillas, femorales y hombros",
                  steps: ["Desde plancha alta, empuja la cadera hacia arriba y atrás.",
                          "Forma una V invertida con los brazos estirados y la cabeza entre ellos.",
                          "Lleva los talones hacia el piso sin forzarlos y mantén."],
                  mistakes: "Redondear la espalda. Subir los hombros a las orejas. Doblar mucho las rodillas.")
        case "leg-swing-front":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Femorales y flexores de cadera",
                  steps: ["De pie de lado a un poste o pared, sujétate con una mano.",
                          "Balancea la pierna de afuera hacia adelante y hacia atrás, relajada.",
                          "Aumenta la altura poco a poco con el tronco derecho; cambia de lado."],
                  mistakes: "Echar el tronco hacia atrás. Doblar la pierna de apoyo. Patear de golpe desde el inicio.")
        case "leg-swing-side":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Aductores y glúteo medio",
                  steps: ["De frente a un poste o pared, sujétate con las dos manos.",
                          "Balancea una pierna de lado a lado, cruzando por delante de la otra.",
                          "Aumenta el rango poco a poco sin girar la cadera; cambia de pierna."],
                  mistakes: "Girar la cadera. Inclinar el tronco. Patear de golpe.")
        case "frankenstein-walk":
            Guide(detail: "Peso corporal · calentamiento dinámico · un lado y otro", focus: "Femorales",
                  steps: ["De pie, estira un brazo al frente a la altura del hombro.",
                          "Sube la pierna contraria estirada hacia la mano.",
                          "Bájala, avanza un paso y alterna mientras caminas."],
                  mistakes: "Doblar la rodilla de la patada. Encorvar la espalda. Patear tan fuerte que pierdes el control.")
        case "deep-squat-hold":
            Guide(detail: "Peso corporal · de pie · por tiempo", focus: "Cadera, tobillos y aductores",
                  steps: ["De pie con los pies un poco más abiertos que los hombros y las puntas afuera.",
                          "Baja a una sentadilla lo más profunda que puedas, con los talones en el piso.",
                          "Junta las manos al frente y empuja las rodillas hacia afuera con los codos; mantén."],
                  mistakes: "Despegar los talones. Dejar que las rodillas se metan. Redondear mucho la espalda.")
        case "carioca":
            Guide(detail: "Peso corporal · calentamiento dinámico · por tiempo", focus: "Cadera y coordinación",
                  steps: ["De pie de lado al camino, con los brazos abiertos para equilibrarte.",
                          "Avanza de lado cruzando el pie de atrás por delante y luego por detrás.",
                          "Deja que la cadera gire con cada cruce y regresa hacia el otro lado."],
                  mistakes: "Girar los hombros junto con la cadera. Ver al piso. Ir tan rápido que te tropiezas.")
        default:
            nil
        }
    }
}
