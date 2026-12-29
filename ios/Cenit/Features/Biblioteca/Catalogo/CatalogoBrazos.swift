import Foundation
import CenitDesign

// La biblioteca ampliada: bíceps, antebrazo y tríceps (72 ejercicios; 14 variantes de agarre y postura). Ver
// `LibraryCatalog.more`.
extension LibraryCatalog {
    static let arms: [Extra] = [
        Extra(key: "ez-bar-curl", name: "Curl con barra Z", nameEN: "EZ-bar curl", muscle: .biceps, load: .barbell,
              equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "db-curl", name: "Curl con mancuernas", nameEN: "Dumbbell curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "preacher-curl", name: "Curl predicador", nameEN: "Preacher curl", muscle: .biceps, load: .barbell,
              equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "db-preacher-curl", name: "Curl predicador con mancuerna", nameEN: "Dumbbell preacher curl", muscle: .biceps,
              load: .dumbbells, unilateral: true),
        Extra(key: "machine-curl", name: "Curl en máquina", nameEN: "Machine biceps curl", muscle: .biceps, load: .machine),
        Extra(key: "incline-db-curl", name: "Curl inclinado", nameEN: "Incline dumbbell curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "cable-curl", name: "Curl en polea", nameEN: "Cable curl", muscle: .biceps, load: .cable),
        Extra(key: "bayesian-curl", name: "Curl bayesiano", nameEN: "Bayesian cable curl", muscle: .biceps, load: .cable,
              unilateral: true),
        Extra(key: "concentration-curl", name: "Curl concentrado", nameEN: "Concentration curl", muscle: .biceps,
              load: .dumbbells, unilateral: true),
        Extra(key: "spider-curl", name: "Curl araña", nameEN: "Spider curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "cable-hammer-curl", name: "Curl martillo en polea con cuerda", nameEN: "Rope hammer curl", muscle: .biceps,
              load: .cable),
        Extra(key: "zottman-curl", name: "Curl Zottman", nameEN: "Zottman curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "reverse-curl", name: "Curl invertido", nameEN: "Reverse curl", muscle: .biceps, load: .barbell),
        Extra(key: "wrist-curl", name: "Curl de muñeca", nameEN: "Wrist curl", muscle: .biceps, load: .barbell),
        Extra(key: "reverse-wrist-curl", name: "Curl de muñeca invertido", nameEN: "Reverse wrist curl", muscle: .biceps,
              load: .barbell),
        Extra(key: "dead-hang", name: "Colgarse de la barra", nameEN: "Dead hang", muscle: .biceps, load: .bodyweight,
              secondary: [.back], measure: .time),
        Extra(key: "rope-pushdown", name: "Tríceps en polea con cuerda", nameEN: "Rope pushdown", muscle: .triceps, load: .cable),
        Extra(key: "reverse-grip-pushdown", name: "Tríceps en polea con agarre supino", nameEN: "Reverse-grip pushdown",
              muscle: .triceps, load: .cable),
        Extra(key: "single-arm-pushdown", name: "Tríceps en polea a un brazo", nameEN: "Single-arm cable pushdown",
              muscle: .triceps, load: .cable, unilateral: true),
        Extra(key: "db-skull-crusher", name: "Press francés con mancuernas", nameEN: "Dumbbell skull crusher", muscle: .triceps,
              load: .dumbbells),
        Extra(key: "db-overhead-extension", name: "Extensión de tríceps en copa", nameEN: "Dumbbell overhead triceps extension",
              muscle: .triceps, load: .dumbbells),
        Extra(key: "triceps-kickback", name: "Patada de tríceps", nameEN: "Triceps kickback", muscle: .triceps, load: .dumbbells,
              unilateral: true),
        Extra(key: "cable-kickback-triceps", name: "Patada de tríceps en polea", nameEN: "Cable triceps kickback",
              muscle: .triceps, load: .cable, unilateral: true),
        Extra(key: "close-grip-bench-press", name: "Press banca cerrado", nameEN: "Close-grip bench press", muscle: .triceps,
              load: .barbell, secondary: [.chest, .shoulders]),
        Extra(key: "bench-dip", name: "Fondos en banco", nameEN: "Bench dips", muscle: .triceps, load: .bodyweight,
              secondary: [.chest, .shoulders], measure: .reps),
        Extra(key: "diamond-push-up", name: "Lagartijas diamante", nameEN: "Diamond push-ups", muscle: .triceps,
              load: .bodyweight, secondary: [.chest, .shoulders], measure: .reps),
        Extra(key: "machine-triceps-extension", name: "Extensión de tríceps en máquina", nameEN: "Machine triceps extension",
              muscle: .triceps, load: .machine),
        Extra(key: "machine-dip", name: "Fondos en máquina", nameEN: "Machine dip", muscle: .triceps, load: .machine,
              secondary: [.chest, .shoulders]),
        // Tanda de Free Exercise DB
        Extra(key: "cross-body-hammer-curl", name: "Curl martillo cruzado", nameEN: "Cross-body hammer curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "incline-hammer-curl", name: "Curl martillo inclinado", nameEN: "Incline hammer curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "cable-preacher-curl", name: "Curl predicador en polea", nameEN: "Cable preacher curl", muscle: .biceps, load: .cable),
        Extra(key: "high-cable-curl", name: "Curl en polea alta", nameEN: "High cable curl", muscle: .biceps, load: .cable),
        Extra(key: "single-arm-cable-curl", name: "Curl en polea a un brazo", nameEN: "Single-arm cable curl", muscle: .biceps, load: .cable, unilateral: true),
        Extra(key: "drag-curl", name: "Curl arrastrado", nameEN: "Drag curl", muscle: .biceps, load: .barbell),
        Extra(key: "wrist-roller", name: "Rodillo de muñeca", nameEN: "Wrist roller", muscle: .biceps, load: .barbell, equipment: "Rodillo de muñeca", equipmentEN: "Wrist roller"),
        Extra(key: "plate-pinch", name: "Pinza con discos", nameEN: "Plate pinch", muscle: .biceps, load: .barbell, measure: .weightAndTime, equipment: "Discos", equipmentEN: "Plates"),
        Extra(key: "behind-back-wrist-curl", name: "Curl de muñeca por detrás", nameEN: "Behind-the-back wrist curl", muscle: .biceps, load: .barbell),
        Extra(key: "one-arm-db-overhead-extension", name: "Extensión de tríceps en copa a una mano", nameEN: "Single-arm overhead triceps extension", muscle: .triceps, load: .dumbbells, unilateral: true),
        Extra(key: "barbell-overhead-extension", name: "Extensión de tríceps con barra sobre la cabeza", nameEN: "Barbell overhead triceps extension", muscle: .triceps, load: .barbell),
        Extra(key: "cable-skull-crusher", name: "Press francés en polea", nameEN: "Cable skull crusher", muscle: .triceps, load: .cable),
        Extra(key: "jm-press", name: "Press JM", nameEN: "JM press", muscle: .triceps, load: .barbell, secondary: [.chest]),
        Extra(key: "smith-close-grip-press", name: "Press cerrado en Smith", nameEN: "Smith machine close-grip bench press", muscle: .triceps, load: .machine, secondary: [.chest, .shoulders], equipment: "Smith", equipmentEN: "Smith machine"),
        // Tanda 10: tríceps en cada equipo del gimnasio
        Extra(key: "v-bar-pushdown", name: "Tríceps en polea con barra V", nameEN: "V-bar pushdown", muscle: .triceps,
              load: .cable, equipment: "Barra V", equipmentEN: "V-bar"),
        Extra(key: "single-arm-cable-overhead-extension", name: "Extensión de tríceps en polea sobre la cabeza a un brazo",
              nameEN: "Single-arm overhead cable triceps extension", muscle: .triceps, load: .cable, unilateral: true),
        Extra(key: "band-pushdown", name: "Tríceps con banda", nameEN: "Band triceps pushdown", muscle: .triceps,
              load: .bodyweight, measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "band-overhead-extension", name: "Extensión de tríceps con banda sobre la cabeza",
              nameEN: "Band overhead triceps extension", muscle: .triceps, load: .bodyweight, measure: .reps,
              equipment: "Banda", equipmentEN: "Band"),
        // Tanda 11 (cada movimiento con el equipo con que se hace)
        Extra(key: "band-curl", name: "Curl con banda", nameEN: "Band curl", muscle: .biceps, load: .bodyweight, measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "seated-db-curl", name: "Curl sentado con mancuernas", nameEN: "Seated dumbbell curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "db-reverse-curl", name: "Curl invertido con mancuernas", nameEN: "Dumbbell reverse curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "cable-reverse-curl", name: "Curl invertido en polea", nameEN: "Cable reverse curl", muscle: .biceps, load: .cable),
        Extra(key: "ez-reverse-curl", name: "Curl invertido con barra Z", nameEN: "EZ-bar reverse curl", muscle: .biceps, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "curl-21s", name: "Curl 21", nameEN: "21s biceps curl", muscle: .biceps, load: .barbell),
        Extra(key: "trx-curl", name: "Curl en TRX", nameEN: "TRX biceps curl", muscle: .biceps, load: .bodyweight, measure: .reps, equipment: "TRX", equipmentEN: "TRX"),
        Extra(key: "plate-curl", name: "Curl con disco", nameEN: "Plate curl", muscle: .biceps, load: .dumbbells, equipment: "Disco", equipmentEN: "Plate"),
        Extra(key: "alternating-hammer-curl", name: "Curl martillo alterno", nameEN: "Alternating hammer curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "db-wrist-curl", name: "Curl de muñeca con mancuernas", nameEN: "Dumbbell wrist curl", muscle: .biceps, load: .dumbbells),
        Extra(key: "db-reverse-wrist-curl", name: "Curl de muñeca invertido con mancuernas", nameEN: "Dumbbell reverse wrist curl", muscle: .biceps, load: .dumbbells),
        // Variantes de agarre y postura.
        Extra(key: "wide-grip-barbell-curl", name: "Curl con barra agarre abierto", nameEN: "Wide-grip barbell curl",
              muscle: .biceps, load: .barbell),
        Extra(key: "close-grip-barbell-curl", name: "Curl con barra agarre cerrado", nameEN: "Close-grip barbell curl",
              muscle: .biceps, load: .barbell),
        Extra(key: "ez-bar-cable-curl", name: "Curl en polea con barra Z", nameEN: "EZ-bar cable curl",
              muscle: .biceps, load: .cable, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "hammer-preacher-curl", name: "Curl martillo en predicador", nameEN: "Hammer preacher curl",
              muscle: .biceps, load: .dumbbells, unilateral: true),
        Extra(key: "single-arm-high-cable-curl", name: "Curl en polea alta a un brazo", nameEN: "Single-arm high cable curl",
              muscle: .biceps, load: .cable, unilateral: true),
        Extra(key: "ez-bar-spider-curl", name: "Curl araña con barra Z", nameEN: "EZ-bar spider curl",
              muscle: .biceps, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "ez-bar-skull-crusher", name: "Press francés con barra Z", nameEN: "EZ-bar skull crusher",
              muscle: .triceps, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "incline-skull-crusher", name: "Press francés en banco inclinado", nameEN: "Incline skull crusher",
              muscle: .triceps, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "decline-skull-crusher", name: "Press francés declinado", nameEN: "Decline skull crusher",
              muscle: .triceps, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "ez-bar-overhead-extension", name: "Extensión de tríceps con barra Z sobre la cabeza", nameEN: "EZ-bar overhead triceps extension",
              muscle: .triceps, load: .barbell, equipment: "Barra Z", equipmentEN: "EZ bar"),
        Extra(key: "tate-press", name: "Press Tate", nameEN: "Tate press",
              muscle: .triceps, load: .dumbbells, secondary: [.chest]),
        Extra(key: "cross-body-cable-extension", name: "Extensión de tríceps cruzada en polea", nameEN: "Cross-body cable triceps extension",
              muscle: .triceps, load: .cable, unilateral: true),
        Extra(key: "feet-elevated-bench-dip", name: "Fondos en banco con pies elevados", nameEN: "Feet-elevated bench dips",
              muscle: .triceps, load: .bodyweight, secondary: [.chest, .shoulders], measure: .reps),
        Extra(key: "assisted-dip", name: "Fondos asistidos en máquina", nameEN: "Assisted dips (machine)",
              muscle: .triceps, load: .bodyweight, secondary: [.chest, .shoulders]),
    ]

    static func armsGuide(_ key: String) -> Guide? {
        switch key {
        case "ez-bar-curl":
            Guide(detail: "Barra Z · de pie · flexión de codo", focus: "Bíceps",
                  steps: ["De pie, toma la barra Z por las curvas con las palmas hacia el frente.",
                          "Sube la barra doblando los codos, pegados al cuerpo.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Balancear el cuerpo para subir el peso. Mover los codos hacia adelante. Bajar a medias.")
        case "db-curl":
            Guide(detail: "Mancuernas · de pie · flexión de codo", focus: "Bíceps",
                  steps: ["De pie, una mancuerna en cada mano a los lados, palmas hacia el frente.",
                          "Sube las mancuernas doblando los codos, pegados al cuerpo; juntas o alternando.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Balancear el cuerpo para subir el peso. Mover los codos hacia adelante. Bajar a medias.")
        case "preacher-curl":
            Guide(detail: "Barra Z · banco predicador · flexión de codo", focus: "Bíceps",
                  steps: ["Siéntate con la parte de atrás de los brazos apoyada en el cojín y toma la barra con las palmas hacia arriba.",
                          "Sube la barra doblando los codos, sin despegar los brazos del cojín.",
                          "Baja despacio hasta casi extender los brazos."],
                  mistakes: "Despegar los codos del cojín. Soltar el peso de golpe abajo. Levantar los hombros para ayudarte.")
        case "db-preacher-curl":
            Guide(detail: "Mancuerna · banco predicador · por lado", focus: "Bíceps",
                  steps: ["Apoya la parte de atrás de un brazo en el cojín con la mancuerna en la mano, palma arriba.",
                          "Sube la mancuerna doblando el codo, sin despegar el brazo.",
                          "Baja despacio hasta casi extender el brazo. Termina las reps y cambia de lado."],
                  mistakes: "Despegar el codo del cojín. Soltar el peso de golpe abajo. Girar el torso para ayudarte.")
        case "machine-curl":
            Guide(detail: "Máquina · sentado · flexión de codo", focus: "Bíceps",
                  steps: ["Ajusta el asiento para que los codos queden alineados con el eje de la máquina.",
                          "Toma las manijas con los brazos apoyados en el cojín.",
                          "Sube doblando los codos y baja despacio hasta casi extender los brazos."],
                  mistakes: "Asiento mal ajustado. Despegar los codos del cojín. Soltar el peso de golpe.")
        case "incline-db-curl":
            Guide(detail: "Mancuernas · banco inclinado · flexión de codo", focus: "Bíceps, cabeza larga",
                  steps: ["Banco a 45° o 60°. Siéntate recargado con los brazos colgando detrás del cuerpo.",
                          "Sube las mancuernas doblando los codos, sin moverlos hacia adelante.",
                          "Baja despacio hasta extender los brazos por completo."],
                  mistakes: "Despegar la espalda del banco. Mover los codos hacia adelante. Bajar a medias.")
        case "cable-curl":
            Guide(detail: "Polea baja · de pie · flexión de codo", focus: "Bíceps",
                  steps: ["De pie frente a la polea baja, toma la barra o la manija con las palmas hacia arriba.",
                          "Sube la barra doblando los codos, pegados al cuerpo.",
                          "Baja despacio sin soltar la tensión."],
                  mistakes: "Balancear el cuerpo para subir el peso. Mover los codos hacia adelante. Bajar a medias.")
        case "bayesian-curl":
            Guide(detail: "Polea baja · de espaldas · por lado", focus: "Bíceps, cabeza larga",
                  steps: ["De espaldas a la polea baja, toma la manija con una mano y da un paso al frente; el brazo queda atrás.",
                          "Sube la manija doblando el codo, sin llevarlo hacia adelante.",
                          "Baja despacio hasta sentir el estiramiento. Termina las reps y cambia de lado."],
                  mistakes: "Mover el codo hacia adelante. Girar el torso para ayudarte. Bajar a medias.")
        case "concentration-curl":
            Guide(detail: "Mancuerna · sentado · por lado", focus: "Bíceps",
                  steps: ["Siéntate en un banco con las piernas abiertas y apoya el codo en la parte interna del muslo.",
                          "Sube la mancuerna doblando el codo, sin moverlo del muslo.",
                          "Baja despacio hasta extender el brazo. Termina las reps y cambia de lado."],
                  mistakes: "Despegar el codo del muslo. Subir el hombro para ayudarte. Bajar a medias.")
        case "spider-curl":
            Guide(detail: "Mancuernas · pecho en banco inclinado · flexión de codo", focus: "Bíceps, cabeza corta",
                  steps: ["Banco a 45°. Acuéstate boca abajo con el pecho en el respaldo y los brazos colgando.",
                          "Sube las mancuernas doblando los codos, sin moverlos hacia atrás.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Mover los codos hacia atrás. Despegar el pecho del banco. Bajar a medias.")
        case "cable-hammer-curl":
            Guide(detail: "Polea baja · cuerda · agarre neutro", focus: "Bíceps y antebrazo",
                  steps: ["De pie frente a la polea baja, toma la cuerda con las palmas viéndose.",
                          "Sube la cuerda doblando los codos, pegados al cuerpo, sin girar las muñecas.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Balancear el cuerpo para subir el peso. Mover los codos hacia adelante. Bajar a medias.")
        case "zottman-curl":
            Guide(detail: "Mancuernas · de pie · sube supino y baja prono", focus: "Bíceps y antebrazo",
                  steps: ["De pie, una mancuerna en cada mano con las palmas hacia el frente.",
                          "Sube las mancuernas doblando los codos.",
                          "Arriba, gira las palmas hacia abajo y baja despacio así.",
                          "Abajo, regresa las palmas al frente para la siguiente rep."],
                  mistakes: "Bajar rápido y perder la parte lenta. Balancear el cuerpo para subir el peso. Usar tanto peso que no puedes bajar con las palmas abajo.")
        case "reverse-curl":
            Guide(detail: "Barra · de pie · palmas hacia abajo", focus: "Antebrazo y bíceps",
                  steps: ["De pie, toma la barra con las palmas hacia abajo, al ancho de los hombros.",
                          "Sube la barra doblando los codos, pegados al cuerpo, con las muñecas rectas.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Doblar las muñecas hacia abajo. Balancear el cuerpo para subir el peso. Mover los codos hacia adelante.")
        case "wrist-curl":
            Guide(detail: "Barra · antebrazos en el banco · flexión de muñeca", focus: "Antebrazo",
                  steps: ["Siéntate y apoya los antebrazos en el banco o los muslos, palmas arriba y muñecas fuera del borde.",
                          "Deja que la barra baje hasta la punta de los dedos.",
                          "Cierra la mano y sube la barra doblando solo las muñecas."],
                  mistakes: "Mover los antebrazos en vez de las muñecas. Usar tanto peso que el recorrido se acorta. Ir rápido y con rebote.")
        case "reverse-wrist-curl":
            Guide(detail: "Barra · antebrazos en el banco · extensión de muñeca", focus: "Antebrazo",
                  steps: ["Apoya los antebrazos en el banco, de rodillas frente a él (o sentado, sobre los muslos), con las palmas abajo y las muñecas fuera del borde.",
                          "Baja la barra doblando las muñecas.",
                          "Sube la barra lo más alto que puedas moviendo solo las muñecas."],
                  mistakes: "Mover los antebrazos en vez de las muñecas. Usar demasiado peso. Ir rápido y con rebote.")
        case "dead-hang":
            Guide(detail: "Barra fija · colgado · por tiempo", focus: "Antebrazo y agarre",
                  steps: ["Toma la barra con las palmas al frente, al ancho de los hombros.",
                          "Despega los pies del piso y cuélgate con los brazos extendidos.",
                          "Mantén el cuerpo quieto y aguanta lo más que puedas."],
                  mistakes: "Balancearte. Soltarte de golpe al final. Aguantar la respiración.")
        case "rope-pushdown":
            Guide(detail: "Polea alta · cuerda · extensión de codo", focus: "Tríceps",
                  steps: ["De frente a la polea alta, toma la cuerda con los codos pegados al cuerpo.",
                          "Empuja hacia abajo y separa las puntas de la cuerda al final.",
                          "Sube despacio hasta que los antebrazos queden paralelos al piso, sin mover los codos."],
                  mistakes: "Separar los codos del cuerpo. Echar el torso encima para empujar con el peso del cuerpo. Subir tanto que los codos se mueven.")
        case "reverse-grip-pushdown":
            Guide(detail: "Polea alta · palmas hacia arriba · extensión de codo", focus: "Tríceps",
                  steps: ["De frente a la polea alta, toma la barra con las palmas hacia arriba y los codos pegados al cuerpo.",
                          "Empuja hacia abajo hasta extender los brazos por completo.",
                          "Sube despacio sin mover los codos."],
                  mistakes: "Separar los codos del cuerpo. Doblar las muñecas. Echar el torso encima para empujar.")
        case "single-arm-pushdown":
            Guide(detail: "Polea alta · una manija · por lado", focus: "Tríceps",
                  steps: ["De frente a la polea alta, toma la manija con una mano y el codo pegado al cuerpo.",
                          "Empuja hacia abajo hasta extender el brazo por completo.",
                          "Sube despacio sin mover el codo. Termina las reps y cambia de lado."],
                  mistakes: "Separar el codo del cuerpo. Girar el torso para ayudarte. Subir tanto que el codo se mueve.")
        case "db-skull-crusher":
            Guide(detail: "Mancuernas · acostado · extensión de codo", focus: "Tríceps",
                  steps: ["Acuéstate en el banco con las mancuernas arriba del pecho, palmas viéndose.",
                          "Dobla los codos y baja las mancuernas junto a la cabeza, con los codos apuntando al techo.",
                          "Extiende los brazos para regresar."],
                  mistakes: "Abrir los codos. Mover los hombros y volverlo un press. Bajar rápido y sin control.")
        case "db-overhead-extension":
            Guide(detail: "Mancuerna · sobre la cabeza · extensión de codo", focus: "Tríceps, cabeza larga",
                  steps: ["Sentado o de pie, sostén una mancuerna con las dos manos sobre la cabeza.",
                          "Dobla los codos y baja la mancuerna detrás de la cabeza, codos apuntando al frente.",
                          "Extiende los brazos para subirla."],
                  mistakes: "Abrir los codos. Arquear la espalda baja. Bajar a medias.")
        case "triceps-kickback":
            Guide(detail: "Mancuerna · inclinado al frente · por lado", focus: "Tríceps",
                  steps: ["Apoya una mano y una rodilla en el banco, espalda recta; el brazo de trabajo con el codo pegado al cuerpo.",
                          "Extiende el brazo hacia atrás hasta que quede recto.",
                          "Regresa despacio sin mover el codo. Termina las reps y cambia de lado."],
                  mistakes: "Bajar el codo y balancear el brazo. Usar demasiado peso. Girar el torso.")
        case "cable-kickback-triceps":
            Guide(detail: "Polea baja · inclinado al frente · por lado", focus: "Tríceps",
                  steps: ["Polea baja sin manija. Toma el cable con una mano e inclínate al frente, codo pegado al cuerpo.",
                          "Extiende el brazo hacia atrás hasta que quede recto.",
                          "Regresa despacio sin mover el codo. Termina las reps y cambia de lado."],
                  mistakes: "Mover el codo hacia adelante y atrás. Girar el torso. Regresar de golpe.")
        case "close-grip-bench-press":
            Guide(detail: "Barra · banco plano · agarre al ancho de los hombros", focus: "Tríceps y pecho",
                  steps: ["Acuéstate con los ojos bajo la barra y tómala al ancho de los hombros.",
                          "Baja la barra a la parte baja del pecho con los codos pegados al cuerpo.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Tomar la barra tan cerrada que duelen las muñecas. Abrir los codos. Rebotar la barra en el pecho.")
        case "bench-dip":
            Guide(detail: "Peso corporal · manos en un banco · empuje", focus: "Tríceps",
                  steps: ["Siéntate en la orilla del banco con las manos junto a la cadera y desliza la cadera al frente.",
                          "Baja doblando los codos hacia atrás hasta que queden a 90°.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Bajar de más y forzar los hombros. Abrir los codos hacia los lados. Alejar la cadera del banco.")
        case "diamond-push-up":
            Guide(detail: "Peso corporal · manos juntas · empuje", focus: "Tríceps y pecho",
                  steps: ["Manos juntas bajo el pecho, formando un rombo con pulgares e índices; cuerpo en línea recta.",
                          "Baja el pecho hacia las manos con los codos pegados al cuerpo.",
                          "Empuja hasta extender los brazos."],
                  mistakes: "Dejar caer la cadera. Abrir los codos a los lados. Bajar a medias.")
        case "machine-triceps-extension":
            Guide(detail: "Máquina · sentado · extensión de codo", focus: "Tríceps",
                  steps: ["Ajusta el asiento para que los codos queden alineados con el eje de la máquina.",
                          "Apoya los brazos en el cojín y toma las manijas.",
                          "Extiende los brazos hasta casi trabar y regresa despacio."],
                  mistakes: "Asiento mal ajustado. Despegar los codos del cojín. Soltar el peso de golpe.")
        case "machine-dip":
            Guide(detail: "Máquina · sentado · empuje hacia abajo", focus: "Tríceps y pecho",
                  steps: ["Ajusta el asiento para que las manijas queden a los lados del torso.",
                          "Espalda pegada al respaldo y hombros abajo.",
                          "Empuja las manijas hacia abajo hasta extender los brazos y sube despacio."],
                  mistakes: "Subir los hombros hacia las orejas. Inclinarte al frente para empujar. Dejar que el peso suba de golpe.")
        case "cross-body-hammer-curl":
            Guide(detail: "Mancuernas · de pie · flexión de codo cruzando el cuerpo", focus: "Bíceps y braquial",
                  steps: ["De pie, una mancuerna en cada mano a los lados, palmas viéndose.",
                          "Sube una mancuerna cruzando frente al pecho hacia el hombro contrario, sin girar la muñeca.",
                          "Baja despacio y alterna con el otro brazo."],
                  mistakes: "Balancear el cuerpo para subir el peso. Despegar el codo del costado. Bajar a medias.")
        case "incline-hammer-curl":
            Guide(detail: "Mancuernas · banco inclinado · palmas viéndose", focus: "Bíceps y braquial",
                  steps: ["Siéntate en el banco a unos 55° con la espalda apoyada y los brazos colgando, palmas viéndose.",
                          "Sube las mancuernas doblando los codos, sin adelantarlos.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Despegar la espalda del respaldo. Adelantar los codos al subir. Girar las muñecas: es martillo de principio a fin.")
        case "cable-preacher-curl":
            Guide(detail: "Polea baja · banco predicador · flexión de codo", focus: "Bíceps",
                  steps: ["Pon el banco predicador frente a la polea baja y engancha una barra corta.",
                          "Siéntate con la parte de atrás de los brazos en el cojín y toma la barra con las palmas arriba.",
                          "Sube la barra doblando los codos, sin despegar los brazos del cojín.",
                          "Baja despacio hasta casi estirar los brazos."],
                  mistakes: "Despegar los codos del cojín. Soltar el peso de golpe abajo. Levantar los hombros para ayudarte.")
        case "high-cable-curl":
            Guide(detail: "Dos poleas altas · brazos abiertos · flexión de codo", focus: "Bíceps",
                  steps: ["Párate en medio de dos poleas altas y toma un estribo con cada mano, palmas arriba.",
                          "Con los brazos abiertos a la altura de los hombros, dobla los codos y lleva las manos hacia las orejas.",
                          "Regresa despacio hasta estirar los brazos sin bajar los codos."],
                  mistakes: "Bajar los codos al doblar los brazos. Inclinarte hacia una polea. Soltar el peso de golpe.")
        case "single-arm-cable-curl":
            Guide(detail: "Polea baja · estribo · por lado", focus: "Bíceps",
                  steps: ["De pie frente a la polea baja, toma el estribo con una mano, palma hacia el frente.",
                          "Sube el estribo doblando el codo, pegado al cuerpo.",
                          "Baja despacio hasta estirar el brazo. Termina las reps y cambia de lado."],
                  mistakes: "Balancear el cuerpo para subir el peso. Mover el codo hacia adelante. Bajar a medias.")
        case "drag-curl":
            Guide(detail: "Barra · de pie · codos hacia atrás", focus: "Bíceps",
                  steps: ["De pie, toma la barra con las palmas al frente, al ancho de los hombros.",
                          "Sube la barra arrastrándola pegada al cuerpo mientras los codos se van hacia atrás.",
                          "Cuando llegue al pecho bajo, baja despacio por el mismo camino."],
                  mistakes: "Adelantar los codos como en el curl normal. Despegar la barra del cuerpo. Echarte hacia atrás para subir.")
        case "wrist-roller":
            Guide(detail: "Rodillo con cuerda y disco · brazos al frente · antebrazo", focus: "Antebrazo",
                  steps: ["De pie, toma el rodillo con las palmas abajo y los brazos estirados al frente, a la altura de los hombros.",
                          "Gira el rodillo con las muñecas, una mano tras otra, hasta que la cuerda suba el disco hasta arriba.",
                          "Desenrolla despacio, también con las muñecas, hasta que el disco baje."],
                  mistakes: "Bajar los brazos o doblar los codos. Dejar que el disco caiga de golpe. Girar con los hombros en vez de las muñecas.")
        case "plate-pinch":
            Guide(detail: "Discos · de pie · agarre de pinza", focus: "Antebrazo y agarre",
                  steps: ["Junta dos discos con el lado liso hacia afuera.",
                          "Tómalos por la orilla solo con los dedos y el pulgar, uno en cada mano.",
                          "Quédate de pie con los brazos estirados y aguanta el tiempo que marcaste."],
                  mistakes: "Apoyar los discos en las piernas. Doblar los codos o encoger los hombros. Usar discos con asa o con borde que se enganchan.")
        case "behind-back-wrist-curl":
            Guide(detail: "Barra · de pie · detrás de los muslos", focus: "Antebrazo",
                  steps: ["De pie, toma la barra detrás de los muslos con las palmas hacia atrás y los brazos estirados.",
                          "Deja que la barra ruede hacia los dedos y súbela doblando solo las muñecas.",
                          "Aprieta arriba un segundo y baja despacio."],
                  mistakes: "Doblar los codos o encoger los hombros. Hacer el recorrido corto. Usar tanto peso que la barra se te resbala.")
        case "one-arm-db-overhead-extension":
            Guide(detail: "Mancuerna · de pie · sobre la cabeza, por lado", focus: "Tríceps, cabeza larga",
                  steps: ["De pie, sube una mancuerna sobre la cabeza con el brazo estirado.",
                          "Sin mover el codo, baja la mancuerna detrás de la cabeza.",
                          "Estira el brazo hasta arriba. Termina las reps y cambia de lado."],
                  mistakes: "Abrir el codo hacia afuera. Arquear la espalda baja. Bajar a medias.")
        case "barbell-overhead-extension":
            Guide(detail: "Barra · de pie · sobre la cabeza", focus: "Tríceps, cabeza larga",
                  steps: ["De pie, sube la barra sobre la cabeza con agarre cerrado y los brazos estirados.",
                          "Sin mover los codos, baja la barra detrás de la cabeza.",
                          "Estira los brazos hasta arriba."],
                  mistakes: "Abrir los codos hacia los lados. Arquear la espalda baja. Usar tanto peso que la barra te jala hacia atrás.")
        case "cable-skull-crusher":
            Guide(detail: "Polea baja · acostado en banco · extensión de codo", focus: "Tríceps",
                  steps: ["Pon un banco plano frente a la polea baja y acuéstate con la cabeza hacia la polea.",
                          "Toma la barra corta con los brazos estirados sobre la cara.",
                          "Sin mover los codos, baja la barra hacia la frente y estira de nuevo."],
                  mistakes: "Abrir los codos hacia los lados. Mover los brazos como en un pullover. Soltar el peso de golpe.")
        case "jm-press":
            Guide(detail: "Barra · banco plano · entre press cerrado y press francés", focus: "Tríceps",
                  steps: ["Acuéstate en el banco y toma la barra con agarre cerrado, un poco más angosto que los hombros.",
                          "Baja la barra hacia la barbilla doblando los codos, que apuntan hacia los pies.",
                          "Empuja hasta estirar los brazos."],
                  mistakes: "Abrir los codos hacia los lados. Bajar la barra al pecho como en el press. Usar tanto peso que pierdes el control cerca de la cara.")
        case "smith-close-grip-press":
            Guide(detail: "Smith · banco plano · agarre cerrado", focus: "Tríceps y pecho",
                  steps: ["Acuéstate en el banco bajo la barra, que quede sobre el pecho bajo.",
                          "Toma la barra al ancho de los hombros o un poco menos y destrábala.",
                          "Baja la barra al pecho con los codos pegados al cuerpo.",
                          "Empuja hasta estirar los brazos."],
                  mistakes: "Cerrar tanto el agarre que te duelen las muñecas. Abrir los codos. Rebotar la barra en el pecho.")
        case "v-bar-pushdown":
            Guide(detail: "Polea alta · barra V · extensión de codo", focus: "Tríceps",
                  steps: ["Pon la barra V en la polea alta y tómala con las manos juntas, una de cada lado.",
                          "Codos pegados a los costados y el torso un poco inclinado al frente.",
                          "Empuja hacia abajo hasta extender los codos y regresa despacio hasta la altura del pecho."],
                  mistakes: "Despegar los codos del cuerpo. Echar el peso del cuerpo encima de la barra. Subir las manos más arriba del pecho.")
        case "single-arm-cable-overhead-extension":
            Guide(detail: "Polea · de espaldas · un brazo sobre la cabeza", focus: "Tríceps, cabeza larga",
                  steps: ["Pon un estribo en la polea, a la altura de la cintura, tómalo con una mano y date la vuelta, de espaldas a la polea.",
                          "Sube el codo junto a la cabeza, apuntando al frente, con la mano detrás de la nuca.",
                          "Extiende el codo hasta estirar el brazo arriba y regresa despacio detrás de la cabeza."],
                  mistakes: "Abrir el codo hacia afuera. Arquear la espalda baja para subir el peso. Mover el hombro en vez del codo.")
        case "band-pushdown":
            Guide(detail: "Banda · anclada arriba · extensión de codo", focus: "Tríceps",
                  steps: ["Amarra la banda a algo alto y firme y toma una punta en cada mano.",
                          "Codos pegados a los costados y el torso un poco inclinado al frente.",
                          "Empuja hacia abajo hasta extender los codos y regresa despacio hasta la altura del pecho."],
                  mistakes: "Despegar los codos del cuerpo. Pararte tan cerca que la banda no se estira. Soltar la tensión de golpe al subir.")
        case "band-overhead-extension":
            Guide(detail: "Banda · de pie · brazos sobre la cabeza", focus: "Tríceps, cabeza larga",
                  steps: ["Pisa una punta de la banda con el pie de atrás y toma la otra con las dos manos detrás de la nuca.",
                          "Codos arriba, junto a la cabeza, apuntando al frente.",
                          "Extiende los codos hasta estirar los brazos arriba y regresa despacio detrás de la cabeza."],
                  mistakes: "Abrir los codos hacia los lados. Arquear la espalda baja. Dejar que la banda te jale las manos de regreso.")
        case "band-curl":
            Guide(detail: "Banda bajo los pies · de pie · flexión de codo", focus: "Bíceps",
                  steps: ["Párate sobre la banda con los pies al ancho de la cadera y toma una punta en cada mano, palmas al frente.",
                          "Sube las manos doblando los codos, pegados al cuerpo.",
                          "Aprieta arriba y baja despacio, sin dejar que la banda te jale."],
                  mistakes: "Mover los codos hacia adelante. Balancear el cuerpo. Dejar la banda tan floja que abajo no cuesta.")
        case "seated-db-curl":
            Guide(detail: "Mancuernas · sentado en banco · flexión de codo", focus: "Bíceps",
                  steps: ["Siéntate en la orilla del banco o con el respaldo derecho, una mancuerna en cada mano a los lados.",
                          "Con las palmas al frente, sube las mancuernas doblando los codos, sin moverlos.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Echar el torso atrás para subir. Mover los codos hacia adelante. Bajar a medias.")
        case "db-reverse-curl":
            Guide(detail: "Mancuernas · de pie · palmas hacia abajo", focus: "Antebrazo y bíceps",
                  steps: ["De pie, una mancuerna en cada mano con las palmas hacia atrás, frente a los muslos.",
                          "Sube doblando los codos, pegados al cuerpo, con las muñecas rectas.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Doblar las muñecas hacia abajo. Balancear el cuerpo. Girar las palmas a medio camino.")
        case "cable-reverse-curl":
            Guide(detail: "Polea baja · barra recta · palmas hacia abajo", focus: "Antebrazo y bíceps",
                  steps: ["De pie frente a la polea baja, toma la barra recta con las palmas hacia abajo, al ancho de los hombros.",
                          "Sube la barra doblando los codos, pegados al cuerpo, con las muñecas rectas.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Doblar las muñecas hacia abajo. Echarte hacia atrás. Mover los codos al frente.")
        case "ez-reverse-curl":
            Guide(detail: "Barra Z · de pie · palmas hacia abajo", focus: "Antebrazo y bíceps",
                  steps: ["De pie, toma la barra Z por las curvas de afuera con las palmas hacia abajo.",
                          "Sube la barra doblando los codos, pegados al cuerpo, con las muñecas rectas.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Doblar las muñecas hacia abajo. Balancear el cuerpo. Mover los codos hacia adelante.")
        case "curl-21s":
            Guide(detail: "Barra · de pie · 7 abajo, 7 arriba y 7 completas", focus: "Bíceps",
                  steps: ["De pie, toma la barra con las palmas al frente, al ancho de los hombros.",
                          "Haz 7 de la mitad de abajo: de brazos estirados hasta que los antebrazos queden paralelos al piso.",
                          "Sin descansar, haz 7 de la mitad de arriba: de paralelos hasta arriba.",
                          "Termina con 7 completas. Anótalo como una serie de 21."],
                  mistakes: "Usar el peso de tu curl normal: se acaba antes. Balancear el cuerpo al cansarte. Descansar entre las tres partes.")
        case "trx-curl":
            Guide(detail: "TRX · inclinado hacia atrás · flexión de codo", focus: "Bíceps",
                  steps: ["Toma las asas con las palmas arriba y échate hacia atrás con el cuerpo recto y los brazos estirados al frente.",
                          "Sin bajar los codos, dóblalos y lleva las manos hacia la frente.",
                          "Baja despacio hasta estirar los brazos. Entre más acostado, más difícil."],
                  mistakes: "Bajar los codos y convertirlo en remo. Doblar la cadera. Dejarte caer al bajar.")
        case "plate-curl":
            Guide(detail: "Disco · de pie · flexión de codo", focus: "Bíceps y antebrazo",
                  steps: ["De pie, toma un disco por los lados con las dos manos frente a los muslos.",
                          "Sube el disco doblando los codos, pegados al cuerpo, hasta la altura del pecho.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Balancear el cuerpo. Mover los codos hacia adelante. Usar un disco tan grande que te pega en la cara arriba.")
        case "alternating-hammer-curl":
            Guide(detail: "Mancuernas · agarre neutro · un brazo y luego el otro", focus: "Bíceps y antebrazo",
                  steps: ["De pie, mancuernas a los lados con las palmas viendo hacia el cuerpo.",
                          "Sube una mancuerna doblando el codo, sin girar la muñeca; la otra espera abajo.",
                          "Bájala despacio y sube la otra."],
                  mistakes: "Balancear el cuerpo de lado a lado. Mover el codo hacia adelante. Bajar a medias para ir más rápido.")
        case "db-wrist-curl":
            Guide(detail: "Mancuernas · antebrazos en los muslos · flexión de muñeca", focus: "Antebrazo",
                  steps: ["Siéntate y apoya los antebrazos en los muslos con una mancuerna en cada mano, palmas arriba y muñecas fuera de las rodillas.",
                          "Deja que las mancuernas bajen hasta la punta de los dedos.",
                          "Cierra las manos y sube las mancuernas doblando solo las muñecas."],
                  mistakes: "Mover los antebrazos en vez de las muñecas. Usar tanto peso que el recorrido se acorta. Ir rápido y con rebote.")
        case "db-reverse-wrist-curl":
            Guide(detail: "Mancuernas · antebrazos en los muslos · extensión de muñeca", focus: "Antebrazo",
                  steps: ["Siéntate y apoya los antebrazos en los muslos con una mancuerna en cada mano, palmas abajo y muñecas fuera de las rodillas.",
                          "Deja que las mancuernas bajen doblando las muñecas.",
                          "Sube los nudillos lo más alto que puedas, moviendo solo las muñecas."],
                  mistakes: "Levantar los antebrazos de los muslos. Usar mucho peso: este lado es más débil. Ir rápido.")
        case "wide-grip-barbell-curl":
            Guide(detail: "Barra recta · manos más abiertas que los hombros", focus: "Bíceps (cabeza corta)",
                  steps: ["Toma la barra con las palmas al frente y las manos más abiertas que los hombros.",
                          "Pega los codos a los costados.",
                          "Sube la barra doblando los codos, sin moverlos de su lugar.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Mecer el cuerpo. Adelantar los codos al subir. Abrir tanto las manos que molestan las muñecas.")
        case "close-grip-barbell-curl":
            Guide(detail: "Barra recta · manos más juntas que los hombros", focus: "Bíceps (cabeza larga)",
                  steps: ["Toma la barra con las palmas al frente y las manos un palmo más juntas que los hombros.",
                          "Pega los codos a los costados.",
                          "Sube la barra doblando los codos, sin moverlos.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Mecer el cuerpo. Juntar tanto las manos que se doblan las muñecas. Subir los codos al final.")
        case "ez-bar-cable-curl":
            Guide(detail: "Polea baja · barra Z · de pie", focus: "Bíceps",
                  steps: ["Engancha la barra Z en la polea baja y tómala en la parte inclinada.",
                          "Párate a un paso de la polea con los codos pegados a los costados.",
                          "Sube la barra doblando los codos hasta el pecho.",
                          "Baja despacio sin soltar la tensión abajo."],
                  mistakes: "Echarse para atrás. Adelantar los codos. Pararse tan cerca que el cable roza las piernas.")
        case "hammer-preacher-curl":
            Guide(detail: "Mancuerna · banco predicador · palma hacia adentro", focus: "Braquial, bíceps",
                  steps: ["Apoya el brazo en el cojín del predicador con una mancuerna y la palma viendo hacia adentro.",
                          "Empieza con el brazo casi estirado.",
                          "Sube la mancuerna sin despegar el brazo del cojín, con el pulgar hacia arriba.",
                          "Baja despacio y cambia de brazo al terminar."],
                  mistakes: "Despegar el codo del cojín. Estirar de golpe abajo. Girar la muñeca al subir.")
        case "single-arm-high-cable-curl":
            Guide(detail: "Polea alta · brazo a la altura del hombro · un brazo", focus: "Bíceps",
                  steps: ["Pon la polea a la altura del hombro o un poco más arriba y toma el estribo con una mano.",
                          "Párate de lado con el brazo estirado hacia la polea.",
                          "Dobla el codo llevando la mano hacia la cabeza, sin bajar el brazo.",
                          "Regresa despacio hasta estirar el brazo y cambia de lado al terminar."],
                  mistakes: "Bajar el codo al jalar. Girar el tronco. Soltar el peso de golpe.")
        case "ez-bar-spider-curl":
            Guide(detail: "Barra Z · pecho en el banco inclinado", focus: "Bíceps",
                  steps: ["Acuéstate boca abajo en un banco inclinado con el pecho en el respaldo.",
                          "Deja colgar los brazos derechos y toma la barra Z en la parte inclinada.",
                          "Sube la barra doblando los codos, sin moverlos hacia adelante.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Despegar el pecho del banco. Mover los codos. Usar impulso.")
        case "ez-bar-skull-crusher":
            Guide(detail: "Barra Z · acostado · banco plano", focus: "Tríceps",
                  steps: ["Acuéstate en el banco y sube la barra Z sobre el pecho, tomándola en la parte inclinada.",
                          "Inclina un poco los brazos hacia la cabeza.",
                          "Dobla los codos bajando la barra hacia la frente, sin mover los codos.",
                          "Estira los brazos para volver arriba."],
                  mistakes: "Abrir los codos. Mover los hombros y volverlo un press. Bajar sin control hacia la cara.")
        case "incline-skull-crusher":
            Guide(detail: "Barra Z · banco inclinado · codos fijos", focus: "Tríceps (cabeza larga)",
                  steps: ["Recuéstate en un banco inclinado a 30 o 45 grados con la barra Z sobre la cara.",
                          "Lleva un poco los brazos hacia atrás, en línea con el respaldo.",
                          "Dobla los codos bajando la barra por detrás de la cabeza.",
                          "Estira los brazos sin mover los codos."],
                  mistakes: "Abrir los codos. Mover los hombros. Golpear el respaldo con la barra.")
        case "decline-skull-crusher":
            Guide(detail: "Barra Z · banco declinado · codos fijos", focus: "Tríceps",
                  steps: ["Acuéstate en el banco declinado con las piernas enganchadas y la barra Z sobre el pecho.",
                          "Mantén los brazos casi verticales.",
                          "Dobla los codos bajando la barra hacia la frente.",
                          "Estira los brazos sin mover los codos."],
                  mistakes: "Abrir los codos. Bajar la barra hasta el cuello. Usar tanto peso que los hombros se mueven.")
        case "ez-bar-overhead-extension":
            Guide(detail: "Barra Z · sobre la cabeza · de pie o sentado", focus: "Tríceps (cabeza larga)",
                  steps: ["Toma la barra Z en la parte inclinada y súbela sobre la cabeza con los brazos estirados.",
                          "Mantén los codos apuntando al frente, cerca de la cabeza.",
                          "Baja la barra por detrás de la cabeza doblando solo los codos.",
                          "Estira los brazos para volver arriba."],
                  mistakes: "Abrir los codos. Arquear la espalda baja. Bajar tan rápido que la barra golpea la nuca.")
        case "tate-press":
            Guide(detail: "Mancuernas · acostado · codos hacia afuera", focus: "Tríceps",
                  steps: ["Acuéstate en el banco con las mancuernas arriba del pecho y las palmas hacia los pies.",
                          "Abre los codos hacia los lados.",
                          "Dobla los codos bajando las mancuernas hasta que toquen el pecho.",
                          "Estira los brazos para volver arriba sin mover los hombros."],
                  mistakes: "Cerrar los codos y volverlo un press. Dejar caer las mancuernas sobre el pecho. Usar mucho peso.")
        case "cross-body-cable-extension":
            Guide(detail: "Polea alta · cable cruzado · un brazo", focus: "Tríceps (cabeza lateral)",
                  steps: ["Pon la polea arriba y toma el estribo con la mano del lado contrario.",
                          "Párate de frente con el codo doblado y la mano frente al pecho.",
                          "Estira el brazo hacia el costado, sin mover el codo.",
                          "Regresa despacio y cambia de lado al terminar."],
                  mistakes: "Mover el hombro para jalar. Girar el tronco. Dejar que el cable jale el brazo de golpe.")
        case "feet-elevated-bench-dip":
            Guide(detail: "Peso corporal · manos en un banco · talones en otro", focus: "Tríceps",
                  steps: ["Apoya las manos en el borde de un banco detrás de ti y los talones en otro banco al frente.",
                          "Baja la cadera doblando los codos hasta que los brazos queden a 90 grados.",
                          "Mantén la espalda cerca del banco.",
                          "Empuja con las palmas hasta estirar los brazos."],
                  mistakes: "Bajar tanto que los hombros se van al frente. Abrir los codos. Alejar la espalda del banco.")
        case "assisted-dip":
            Guide(detail: "Máquina · rodillas en el cojín · paralelas", focus: "Tríceps, pecho",
                  steps: ["Elige la ayuda de la máquina: más ayuda hace el fondo más fácil; en 0 lo haces con tu peso.",
                          "Toma las paralelas y apoya las rodillas en el cojín.",
                          "Baja doblando los codos hasta que los brazos queden a 90 grados.",
                          "Empuja hasta estirar los brazos."],
                  mistakes: "Bajar tanto que los hombros se van al frente. Abrir mucho los codos. Rebotar abajo.")
        default:
            nil
        }
    }
}
