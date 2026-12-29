import Foundation
import CenitDesign

// La biblioteca ampliada: espalda (58 ejercicios; 8 variantes de agarre y postura). Ver `LibraryCatalog.more`.
extension LibraryCatalog {
    static let back: [Extra] = [
        Extra(key: "chin-up", name: "Dominadas supinas", nameEN: "Chin-ups", muscle: .back, load: .bodyweight,
              secondary: [.biceps]),
        Extra(key: "wide-grip-pull-up", name: "Dominadas abiertas", nameEN: "Wide-grip pull-ups", muscle: .back,
              load: .bodyweight, secondary: [.biceps]),
        Extra(key: "neutral-grip-pull-up", name: "Dominadas con agarre neutro", nameEN: "Neutral-grip pull-ups", muscle: .back,
              load: .bodyweight, secondary: [.biceps]),
        Extra(key: "close-grip-lat-pulldown", name: "Jalón con agarre cerrado", nameEN: "Close-grip lat pulldown", muscle: .back,
              load: .cable, secondary: [.biceps]),
        Extra(key: "neutral-grip-lat-pulldown", name: "Jalón con agarre neutro", nameEN: "Neutral-grip lat pulldown",
              muscle: .back, load: .cable, secondary: [.biceps]),
        Extra(key: "reverse-grip-lat-pulldown", name: "Jalón supino", nameEN: "Reverse-grip lat pulldown", muscle: .back,
              load: .cable, secondary: [.biceps]),
        Extra(key: "single-arm-lat-pulldown", name: "Jalón a un brazo", nameEN: "Single-arm lat pulldown", muscle: .back,
              load: .cable, secondary: [.biceps], unilateral: true),
        Extra(key: "machine-lat-pulldown", name: "Jalón en máquina", nameEN: "Machine lat pulldown", muscle: .back,
              load: .machine, secondary: [.biceps]),
        Extra(key: "straight-arm-pulldown", name: "Jalón con brazos rectos", nameEN: "Straight-arm pulldown", muscle: .back,
              load: .cable),
        Extra(key: "t-bar-row", name: "Remo en T", nameEN: "T-bar row", muscle: .back, load: .barbell, secondary: [.biceps],
              equipment: "Barra T", equipmentEN: "T-bar"),
        Extra(key: "seated-cable-row", name: "Remo en polea baja", nameEN: "Seated cable row", muscle: .back, load: .cable,
              secondary: [.biceps]),
        Extra(key: "single-arm-cable-row", name: "Remo a un brazo en polea", nameEN: "Single-arm cable row", muscle: .back,
              load: .cable, secondary: [.biceps], unilateral: true),
        Extra(key: "chest-supported-row", name: "Remo con pecho apoyado", nameEN: "Chest-supported row", muscle: .back,
              load: .dumbbells, secondary: [.biceps]),
        Extra(key: "bent-over-db-row", name: "Remo inclinado con mancuernas", nameEN: "Bent-over dumbbell row", muscle: .back,
              load: .dumbbells, secondary: [.biceps]),
        Extra(key: "reverse-grip-barbell-row", name: "Remo con barra supino", nameEN: "Reverse-grip barbell row", muscle: .back,
              load: .barbell, secondary: [.biceps]),
        Extra(key: "meadows-row", name: "Remo Meadows", nameEN: "Meadows row", muscle: .back, load: .barbell,
              secondary: [.biceps], unilateral: true, equipment: "Barra en landmine", equipmentEN: "Landmine"),
        Extra(key: "machine-high-row", name: "Remo alto en máquina", nameEN: "Machine high row", muscle: .back, load: .machine,
              secondary: [.biceps, .shoulders]),
        Extra(key: "inverted-row", name: "Remo invertido", nameEN: "Inverted row", muscle: .back, load: .bodyweight,
              secondary: [.biceps], measure: .reps),
        Extra(key: "barbell-shrug", name: "Encogimientos con barra", nameEN: "Barbell shrug", muscle: .back, load: .barbell),
        Extra(key: "db-shrug", name: "Encogimientos con mancuernas", nameEN: "Dumbbell shrug", muscle: .back, load: .dumbbells),
        Extra(key: "back-extension", name: "Hiperextensiones", nameEN: "Back extension", muscle: .back, load: .bodyweight,
              secondary: [.glutes, .legs]),
        Extra(key: "superman", name: "Superman", nameEN: "Superman", muscle: .back, load: .bodyweight, secondary: [.glutes],
              measure: .reps),
        Extra(key: "rack-pull", name: "Rack pull", nameEN: "Rack pull", muscle: .back, load: .barbell,
              secondary: [.glutes, .legs]),
        // Tanda de Free Exercise DB
        Extra(key: "assisted-pull-up", name: "Dominadas asistidas en máquina", nameEN: "Assisted pull-ups (machine)", muscle: .back, load: .bodyweight, secondary: [.biceps]),
        Extra(key: "band-assisted-pull-up", name: "Dominadas asistidas con banda", nameEN: "Band-assisted pull-ups", muscle: .back, load: .bodyweight, secondary: [.biceps], measure: .reps, equipment: "Barra fija y banda", equipmentEN: "Pull-up bar and band"),
        Extra(key: "scapular-pull-up", name: "Dominadas escapulares", nameEN: "Scapular pull-ups", muscle: .back, load: .bodyweight, secondary: [.shoulders], measure: .reps, equipment: "Barra fija", equipmentEN: "Pull-up bar"),
        Extra(key: "behind-neck-pulldown", name: "Jalón tras nuca", nameEN: "Behind-the-neck lat pulldown", muscle: .back, load: .cable, secondary: [.biceps, .shoulders]),
        Extra(key: "barbell-pullover", name: "Pullover con barra", nameEN: "Barbell pullover", muscle: .back, load: .barbell, secondary: [.chest, .triceps]),
        Extra(key: "smith-row", name: "Remo en Smith", nameEN: "Smith machine row", muscle: .back, load: .machine, secondary: [.biceps], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "chest-supported-t-bar-row", name: "Remo en T con pecho apoyado", nameEN: "Chest-supported T-bar row", muscle: .back, load: .machine, secondary: [.biceps], equipment: "Máquina de remo en T", equipmentEN: "T-bar row machine"),
        Extra(key: "kettlebell-row", name: "Remo con pesa rusa", nameEN: "Kettlebell row", muscle: .back, load: .dumbbells, secondary: [.biceps], unilateral: true, equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "renegade-row", name: "Remo renegado", nameEN: "Renegade row", muscle: .back, load: .dumbbells, secondary: [.core, .biceps]),
        Extra(key: "trx-row", name: "Remo en TRX", nameEN: "TRX row", muscle: .back, load: .bodyweight, secondary: [.biceps], measure: .reps, equipment: "TRX", equipmentEN: "TRX"),
        Extra(key: "smith-shrug", name: "Encogimientos en Smith", nameEN: "Smith machine shrug", muscle: .back, load: .machine, equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "cable-shrug", name: "Encogimientos en polea", nameEN: "Cable shrug", muscle: .back, load: .cable),
        Extra(key: "machine-shrug", name: "Encogimientos en máquina", nameEN: "Machine shrug", muscle: .back, load: .machine),
        Extra(key: "trap-bar-shrug", name: "Encogimientos con barra hexagonal", nameEN: "Trap bar shrug", muscle: .back, load: .barbell, equipment: "Barra hexagonal", equipmentEN: "Trap bar"),
        // Tanda 11 (cada movimiento con el equipo con que se hace)
        Extra(key: "negative-pull-up", name: "Dominadas negativas", nameEN: "Negative pull-ups", muscle: .back, load: .bodyweight, secondary: [.biceps], measure: .reps, equipment: "Barra fija", equipmentEN: "Pull-up bar"),
        Extra(key: "band-lat-pulldown", name: "Jalón con banda", nameEN: "Band lat pulldown", muscle: .back, load: .bodyweight, secondary: [.biceps], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "single-arm-machine-row", name: "Remo a un brazo en máquina", nameEN: "Single-arm machine row", muscle: .back, load: .machine, secondary: [.biceps], unilateral: true),
        Extra(key: "machine-low-row", name: "Remo bajo en máquina", nameEN: "Machine low row", muscle: .back, load: .machine, secondary: [.biceps]),
        Extra(key: "wide-grip-cable-row", name: "Remo en polea baja con agarre abierto", nameEN: "Wide-grip seated cable row", muscle: .back, load: .cable, secondary: [.biceps, .shoulders]),
        Extra(key: "seal-row", name: "Remo foca", nameEN: "Seal row", muscle: .back, load: .barbell, secondary: [.biceps], equipment: "Barra y banco alto", equipmentEN: "Barbell and high bench"),
        Extra(key: "band-row", name: "Remo con banda", nameEN: "Band row", muscle: .back, load: .bodyweight, secondary: [.biceps], measure: .reps, equipment: "Banda", equipmentEN: "Band"),
        Extra(key: "machine-pullover", name: "Pullover en máquina", nameEN: "Machine pullover", muscle: .back, load: .machine, secondary: [.chest]),
        Extra(key: "machine-back-extension", name: "Extensión lumbar en máquina", nameEN: "Machine back extension", muscle: .back, load: .machine, secondary: [.glutes]),
        Extra(key: "single-arm-machine-pulldown", name: "Jalón a un brazo en máquina", nameEN: "Single-arm machine pulldown", muscle: .back, load: .machine, secondary: [.biceps], unilateral: true),
        Extra(key: "smith-deadlift", name: "Peso muerto en Smith", nameEN: "Smith machine deadlift", muscle: .back, load: .machine, secondary: [.legs, .glutes], equipment: "Smith", equipmentEN: "Smith machine"),
        Extra(key: "kettlebell-deadlift", name: "Peso muerto con pesa rusa", nameEN: "Kettlebell deadlift", muscle: .back, load: .dumbbells, secondary: [.legs, .glutes], equipment: "Pesa rusa", equipmentEN: "Kettlebell"),
        Extra(key: "gorilla-row", name: "Remo gorila", nameEN: "Kettlebell gorilla row", muscle: .back, load: .dumbbells, secondary: [.biceps, .core], equipment: "Pesas rusas", equipmentEN: "Kettlebells"),
        // Variantes de agarre y postura.
        Extra(key: "kneeling-single-arm-pulldown", name: "Jalón a un brazo con media rodilla", nameEN: "Half-kneeling single-arm pulldown",
              muscle: .back, load: .cable, secondary: [.biceps, .core], unilateral: true),
        Extra(key: "rope-straight-arm-pulldown", name: "Jalón con brazos rectos con cuerda", nameEN: "Rope straight-arm pulldown",
              muscle: .back, load: .cable, equipment: "Cuerda", equipmentEN: "Rope"),
        Extra(key: "reverse-grip-cable-row", name: "Remo en polea baja con agarre supino", nameEN: "Underhand seated cable row",
              muscle: .back, load: .cable, secondary: [.biceps]),
        Extra(key: "wide-grip-barbell-row", name: "Remo con barra con agarre abierto", nameEN: "Wide-grip barbell row",
              muscle: .back, load: .barbell, secondary: [.shoulders, .biceps]),
        Extra(key: "reverse-grip-db-row", name: "Remo con mancuernas con agarre supino", nameEN: "Underhand dumbbell row",
              muscle: .back, load: .dumbbells, secondary: [.biceps]),
        Extra(key: "feet-elevated-inverted-row", name: "Remo invertido con pies elevados", nameEN: "Feet-elevated inverted row",
              muscle: .back, load: .bodyweight, secondary: [.biceps, .core], measure: .reps),
        Extra(key: "snatch-grip-deadlift", name: "Peso muerto con agarre de arranque", nameEN: "Snatch-grip deadlift",
              muscle: .back, load: .barbell, secondary: [.legs, .glutes, .shoulders]),
    ]

    static func backGuide(_ key: String) -> Guide? {
        switch key {
        case "chin-up":
            Guide(detail: "Barra fija · palmas hacia ti · jalón vertical", focus: "Espalda y bíceps",
                  steps: ["Cuélgate de la barra con las palmas hacia ti, al ancho de los hombros.",
                          "Baja los hombros y jala llevando los codos hacia las costillas.",
                          "Sube hasta que la barbilla pase la barra.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Patear o balancearte para subir. Quedarte a medio camino abajo. Estirar el cuello para que la barbilla pase.")
        case "wide-grip-pull-up":
            Guide(detail: "Barra fija · agarre ancho · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Cuélgate con las manos bastante más abiertas que los hombros, palmas al frente.",
                          "Baja los hombros y jala llevando los codos hacia abajo y a los lados.",
                          "Sube hasta que la barbilla pase la barra y baja despacio."],
                  mistakes: "Abrir tanto las manos que el recorrido se vuelve muy corto. Balancearte para subir. Bajar a medias.")
        case "neutral-grip-pull-up":
            Guide(detail: "Barra con manijas paralelas · palmas viéndose · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Cuélgate de las manijas paralelas con las palmas viéndose.",
                          "Baja los hombros y jala llevando los codos hacia las costillas.",
                          "Sube hasta que la barbilla pase las manijas y baja despacio."],
                  mistakes: "Patear o balancearte para subir. Quedarte a medio camino abajo. Subir los hombros hacia las orejas.")
        case "close-grip-lat-pulldown":
            Guide(detail: "Polea · triángulo o barra cerrada · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Siéntate con los muslos bajo los soportes y toma el triángulo con las palmas viéndose.",
                          "Inclínate un poco hacia atrás con el pecho arriba.",
                          "Jala el agarre a la parte alta del pecho llevando los codos hacia abajo.",
                          "Sube despacio hasta extender los brazos."],
                  mistakes: "Echarte muy atrás y usar el impulso. Jalar solo con los brazos. Soltar el peso de golpe al subir.")
        case "neutral-grip-lat-pulldown":
            Guide(detail: "Polea · barra de agarre neutro · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Siéntate con los muslos bajo los soportes y toma las manijas con las palmas viéndose.",
                          "Pecho arriba y hombros abajo.",
                          "Jala hacia la parte alta del pecho llevando los codos hacia las costillas.",
                          "Sube despacio hasta extender los brazos."],
                  mistakes: "Echarte muy atrás y usar el impulso. Subir los hombros al jalar. Soltar el peso de golpe al subir.")
        case "reverse-grip-lat-pulldown":
            Guide(detail: "Polea · palmas hacia ti · jalón vertical", focus: "Espalda y bíceps",
                  steps: ["Siéntate con los muslos bajo los soportes y toma la barra con las palmas hacia ti, al ancho de los hombros.",
                          "Inclínate un poco hacia atrás con el pecho arriba.",
                          "Jala la barra a la parte alta del pecho, codos pegados al cuerpo.",
                          "Sube despacio hasta extender los brazos."],
                  mistakes: "Echarte muy atrás y usar el impulso. Jalar solo con los bíceps. Soltar el peso de golpe al subir.")
        case "single-arm-lat-pulldown":
            Guide(detail: "Polea alta · una manija · por lado", focus: "Espalda, dorsales",
                  steps: ["Siéntate o arrodíllate frente a la polea alta y toma la manija con una mano, brazo extendido.",
                          "Jala llevando el codo hacia la cadera, sin girar el torso.",
                          "Sube despacio hasta sentir el estiramiento. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para ayudarte. Jalar hacia el hombro en vez de la cadera. Soltar el peso de golpe.")
        case "machine-lat-pulldown":
            Guide(detail: "Máquina · sentado · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Ajusta el asiento y los soportes para que los muslos queden fijos.",
                          "Toma las manijas con los brazos extendidos y el pecho arriba.",
                          "Jala llevando los codos hacia abajo y a los costados.",
                          "Sube despacio hasta extender los brazos."],
                  mistakes: "Despegar la cadera del asiento. Subir los hombros al jalar. Soltar el peso de golpe al subir.")
        case "straight-arm-pulldown":
            Guide(detail: "Polea alta · brazos rectos · extensión de hombro", focus: "Espalda, dorsales",
                  steps: ["De pie frente a la polea alta, toma la barra o la cuerda con los brazos extendidos.",
                          "Inclina un poco el torso al frente, con los codos apenas doblados.",
                          "Baja la barra en un arco hasta los muslos sin doblar los codos.",
                          "Regresa despacio hasta que los brazos queden arriba de la cabeza."],
                  mistakes: "Doblar los codos y convertirlo en un tríceps. Echar el cuerpo para bajar el peso. Subir los hombros.")
        case "t-bar-row":
            Guide(detail: "Barra T · inclinado al frente · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Párate sobre la barra con los pies al ancho de la cadera y dobla la cadera, espalda recta.",
                          "Toma la manija con los brazos extendidos.",
                          "Jala la manija hacia el abdomen juntando las escápulas.",
                          "Baja con control sin perder la postura."],
                  mistakes: "Redondear la espalda. Levantar el torso para ayudarte con el impulso. Jalar solo con los brazos.")
        case "seated-cable-row":
            Guide(detail: "Polea baja · sentado · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Siéntate con los pies en los apoyos y las rodillas un poco dobladas; toma el agarre con los brazos extendidos.",
                          "Espalda recta y pecho arriba.",
                          "Jala el agarre hacia el abdomen llevando los codos atrás y juntando las escápulas.",
                          "Regresa despacio hasta extender los brazos."],
                  mistakes: "Echarte hacia atrás para jalar con el cuerpo. Redondear la espalda al regresar. Subir los hombros.")
        case "single-arm-cable-row":
            Guide(detail: "Polea · una manija · por lado", focus: "Espalda, dorsales",
                  steps: ["Polea a la altura del pecho o abajo. Toma la manija con una mano, brazo extendido.",
                          "Jala llevando el codo hacia atrás, pegado al cuerpo, sin girar el torso.",
                          "Regresa despacio hasta sentir el estiramiento. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para ayudarte. Subir el hombro al jalar. Soltar el peso de golpe.")
        case "chest-supported-row":
            Guide(detail: "Mancuernas · pecho en banco inclinado · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Banco a 30° o 45°. Acuéstate boca abajo con el pecho en el respaldo y una mancuerna en cada mano.",
                          "Jala las mancuernas hacia la cadera juntando las escápulas.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Despegar el pecho del banco para impulsarte. Subir los hombros hacia las orejas. Bajar a medias.")
        case "bent-over-db-row":
            Guide(detail: "Mancuernas · inclinado al frente · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Pies al ancho de la cadera. Dobla la cadera hasta que el torso quede inclinado, espalda recta.",
                          "Con una mancuerna en cada mano, jala hacia la cadera juntando las escápulas.",
                          "Baja con control sin perder la postura."],
                  mistakes: "Redondear la espalda. Levantar el torso para ayudarte con el impulso. Jalar hacia los hombros.")
        case "reverse-grip-barbell-row":
            Guide(detail: "Barra · palmas hacia arriba · jalón horizontal", focus: "Espalda, dorsales",
                  steps: ["Toma la barra por abajo, con las palmas hacia arriba (hacia ti), al ancho de los hombros.",
                          "Dobla la cadera hasta inclinar el torso unos 45°, espalda recta.",
                          "Jala la barra hacia el ombligo con los codos pegados al cuerpo.",
                          "Baja con control sin perder la postura."],
                  mistakes: "Redondear la espalda. Levantar el torso para ayudarte con el impulso. Jalar solo con los bíceps.")
        case "meadows-row":
            Guide(detail: "Barra en landmine · de lado · por lado", focus: "Espalda, dorsales",
                  steps: ["Párate de lado a la punta de la barra, inclinado al frente, con la mano de afuera en el extremo.",
                          "Apoya el antebrazo libre en el muslo y mantén la espalda recta.",
                          "Jala la barra llevando el codo hacia arriba y atrás.",
                          "Baja despacio hasta sentir el estiramiento. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para subir el peso. Redondear la espalda. Bajar a medias.")
        case "machine-high-row":
            Guide(detail: "Máquina · sentado · jalón de arriba hacia abajo", focus: "Espalda, dorsales y parte media",
                  steps: ["Ajusta el asiento para que las manijas queden arriba de la cabeza, al frente.",
                          "Pecho contra el apoyo y brazos extendidos.",
                          "Jala hacia abajo y atrás hasta que las manos lleguen al pecho.",
                          "Regresa despacio hasta extender los brazos."],
                  mistakes: "Despegar el pecho del apoyo. Subir los hombros al jalar. Soltar el peso de golpe.")
        case "inverted-row":
            Guide(detail: "Peso corporal · barra baja · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Ponte debajo de una barra a la altura de la cadera y tómala un poco más abierta que los hombros.",
                          "Estira las piernas con los talones en el piso; el cuerpo queda en línea recta.",
                          "Jala el pecho hacia la barra juntando las escápulas.",
                          "Baja despacio hasta extender los brazos."],
                  mistakes: "Dejar caer la cadera. Subir solo la barbilla hacia la barra. Bajar a medias.")
        case "barbell-shrug":
            Guide(detail: "Barra · de pie · elevación de hombros", focus: "Trapecio",
                  steps: ["De pie, toma la barra frente a los muslos con los brazos extendidos, un poco más abierta que la cadera.",
                          "Sube los hombros hacia las orejas lo más alto que puedas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Girar los hombros en círculos. Doblar los codos para ayudarte. Hacer recorridos cortos con mucho peso.")
        case "db-shrug":
            Guide(detail: "Mancuernas · de pie · elevación de hombros", focus: "Trapecio",
                  steps: ["De pie, una mancuerna en cada mano a los lados, brazos extendidos.",
                          "Sube los hombros hacia las orejas lo más alto que puedas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Girar los hombros en círculos. Doblar los codos para ayudarte. Adelantar la cabeza al subir.")
        case "back-extension":
            Guide(detail: "Banco de 45° · peso corporal o disco · extensión de cadera", focus: "Espalda baja y glúteos",
                  steps: ["Ajusta el banco para que la almohadilla quede justo debajo de la cadera y engancha los talones.",
                          "Con los brazos cruzados en el pecho o un disco, baja el torso doblando la cadera.",
                          "Sube hasta que el cuerpo quede en línea recta, sin pasarte hacia atrás."],
                  mistakes: "Arquear de más la espalda baja arriba. Subir con impulso. Redondear la espalda al bajar con peso.")
        case "superman":
            Guide(detail: "Peso corporal · boca abajo en el piso · extensión de espalda", focus: "Espalda baja",
                  steps: ["Acuéstate boca abajo con los brazos estirados al frente.",
                          "Despega a la vez brazos, pecho y piernas del piso apretando glúteos y espalda.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Echar la cabeza hacia atrás. Subir con impulso. Doblar las rodillas para despegar las piernas.")
        case "rack-pull":
            Guide(detail: "Barra · desde el rack a la altura de las rodillas · bisagra de cadera", focus: "Espalda, parte alta y baja",
                  steps: ["Pon la barra en los seguros del rack, justo abajo o arriba de las rodillas.",
                          "Pies al ancho de la cadera; dobla la cadera para tomar la barra, espalda recta.",
                          "Empuja la cadera al frente hasta quedar de pie, con la barra pegada a las piernas.",
                          "Baja la barra a los seguros por el mismo camino."],
                  mistakes: "Redondear la espalda. Echarte hacia atrás al terminar arriba. Soltar la barra de golpe sobre los seguros.")
        case "assisted-pull-up":
            Guide(detail: "Máquina asistida · rodillas en el cojín · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Elige la ayuda de la máquina: más ayuda la hace más fácil; en 0 la haces con tu peso.",
                          "Sube al cojín de rodillas y toma los mangos de arriba, un poco más abiertos que los hombros.",
                          "Baja los hombros y jala llevando los codos hacia las costillas hasta que la barbilla pase los mangos.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Poner tanto contrapeso que el ejercicio ya no cuesta. Rebotar abajo. Bajar a medias.")
        case "band-assisted-pull-up":
            Guide(detail: "Barra fija y banda · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Amarra la liga a la barra y mete una rodilla o los pies en el lazo.",
                          "Cuélgate con las manos un poco más abiertas que los hombros, palmas al frente.",
                          "Baja los hombros y jala hasta que la barbilla pase la barra.",
                          "Baja despacio; la liga no debe lanzarte hacia arriba."],
                  mistakes: "Dejar que la liga haga el trabajo y rebotar abajo. Balancearte para subir. Usar siempre la misma liga sin ir a una más delgada.")
        case "scapular-pull-up":
            Guide(detail: "Barra fija · brazos rectos · depresión de hombros", focus: "Espalda, parte media y baja del trapecio",
                  steps: ["Cuélgate de la barra con los brazos rectos y los hombros relajados hacia las orejas.",
                          "Sin doblar los codos, baja y junta los hombros: el pecho sube unos centímetros.",
                          "Aguanta un segundo y vuelve a soltar despacio."],
                  mistakes: "Doblar los codos y convertirlo en media dominada. Balancearte. Soltar de golpe arriba.")
        case "behind-neck-pulldown":
            Guide(detail: "Polea · barra larga · jalón por detrás de la cabeza", focus: "Espalda, dorsales y parte alta",
                  steps: ["Siéntate con los muslos bajo los soportes y toma la barra bastante más abierta que los hombros.",
                          "Lleva la cabeza un poco al frente y baja la barra por detrás hasta la nuca, codos hacia abajo.",
                          "Sube despacio hasta estirar los brazos."],
                  mistakes: "Golpearte la nuca con la barra. Forzarlo si te molestan los hombros: mejor hazlo al pecho. Bajar el peso de golpe.")
        case "barbell-pullover":
            Guide(detail: "Barra · acostado en banco plano · extensión de hombro", focus: "Espalda, dorsales y pecho",
                  steps: ["Acuéstate en el banco y sostén la barra sobre el pecho, agarre al ancho de los hombros y codos apenas doblados.",
                          "Baja la barra en arco por detrás de la cabeza hasta sentir que se estira la espalda.",
                          "Regresa por el mismo arco hasta tenerla sobre el pecho."],
                  mistakes: "Doblar y estirar los codos como si fuera press francés. Arquear la espalda baja al bajar. Usar tanto peso que no controlas el arco.")
        case "smith-row":
            Guide(detail: "Smith · inclinado al frente · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Pon la barra a la altura de las rodillas, tómala un poco más abierta que los hombros y destrábala.",
                          "Dobla la cadera con la espalda recta hasta que el tronco quede casi a 45°.",
                          "Jala la barra hacia el abdomen llevando los codos atrás y bájala despacio."],
                  mistakes: "Redondear la espalda. Levantar el tronco para subir el peso. Bajar la barra de golpe.")
        case "chest-supported-t-bar-row":
            Guide(detail: "Máquina de remo en T · pecho en el cojín · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Párate en la plataforma con el pecho en el cojín inclinado.",
                          "Toma los mangos con los brazos estirados y levanta la palanca.",
                          "Jala los mangos hacia el abdomen juntando las escápulas.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Despegar el pecho del cojín para jalar. Recorridos cortos con mucho peso. Subir los hombros hacia las orejas.")
        case "kettlebell-row":
            Guide(detail: "Pesa rusa · rodilla y mano en el banco · por lado", focus: "Espalda, dorsales",
                  steps: ["Apoya una rodilla y la mano del mismo lado en el banco, con la espalda recta.",
                          "Con la otra mano toma la pesa rusa del asa, el brazo estirado.",
                          "Jala la pesa hacia la cadera con el codo pegado y bájala despacio. Termina las reps y cambia de lado."],
                  mistakes: "Girar el tronco para subir la pesa. Jalar con el bíceps en vez de llevar el codo atrás. Redondear la espalda.")
        case "renegade-row":
            Guide(detail: "Mancuernas · en plancha alta · alternando", focus: "Espalda y abdomen",
                  steps: ["Ponte en plancha alta con las manos en dos mancuernas y los pies un poco abiertos.",
                          "Jala una mancuerna hacia las costillas sin girar la cadera; la otra mano empuja el piso.",
                          "Bájala con control y repite con el otro brazo."],
                  mistakes: "Girar la cadera hacia el lado que jala. Dejar caer la cadera. Juntar los pies: pierdes estabilidad.")
        case "trx-row":
            Guide(detail: "TRX · inclinado hacia atrás · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Toma las asas, camina los pies al frente y échate hacia atrás con el cuerpo recto y los brazos estirados.",
                          "Jala el pecho hacia las manos llevando los codos atrás.",
                          "Baja despacio hasta estirar los brazos. Entre más acostado, más difícil."],
                  mistakes: "Doblar la cadera. Subir solo con los brazos sin juntar las escápulas. Dejar que las correas rocen los brazos.")
        case "smith-shrug":
            Guide(detail: "Smith · de pie · elevación de hombros", focus: "Trapecio",
                  steps: ["Pon la barra a la altura de los muslos, tómala un poco más abierta que la cadera y destrábala.",
                          "Con los brazos estirados, sube los hombros hacia las orejas lo más alto que puedas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Girar los hombros en círculos. Doblar los codos para ayudarte. Hacer recorridos cortos con mucho peso.")
        case "cable-shrug":
            Guide(detail: "Polea baja · barra recta · elevación de hombros", focus: "Trapecio",
                  steps: ["De pie frente a la polea baja, toma la barra recta con los brazos estirados frente a los muslos.",
                          "Sube los hombros hacia las orejas lo más alto que puedas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Girar los hombros en círculos. Doblar los codos para ayudarte. Echarte hacia atrás.")
        case "machine-shrug":
            Guide(detail: "Máquina · de pie · elevación de hombros", focus: "Trapecio",
                  steps: ["Párate entre los mangos y tómalos con los brazos estirados a los lados.",
                          "Sube los hombros hacia las orejas lo más alto que puedas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Girar los hombros en círculos. Doblar los codos para ayudarte. Adelantar la cabeza al subir.")
        case "trap-bar-shrug":
            Guide(detail: "Barra hexagonal · de pie · elevación de hombros", focus: "Trapecio",
                  steps: ["Párate dentro de la barra, levántala con la espalda recta y quédate de pie con los brazos estirados.",
                          "Sube los hombros hacia las orejas lo más alto que puedas.",
                          "Aguanta un segundo arriba y baja despacio."],
                  mistakes: "Girar los hombros en círculos. Doblar los codos para ayudarte. Redondear la espalda al levantar o bajar la barra del piso.")
        case "negative-pull-up":
            Guide(detail: "Barra fija · solo la bajada · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Sube con un salto o desde un banco hasta tener la barbilla sobre la barra.",
                          "Aprieta la espalda y baja lo más despacio que puedas, de 3 a 5 segundos.",
                          "Al estirar los brazos por completo, apóyate y vuelve a subir."],
                  mistakes: "Dejarte caer en la segunda mitad. Bajar tan rápido que no cuesta. Subir jalando con fuerza en lugar de saltar o usar un banco.")
        case "band-lat-pulldown":
            Guide(detail: "Banda anclada arriba · de rodillas · jalón vertical", focus: "Espalda, dorsales",
                  steps: ["Amarra la banda arriba de una barra y arrodíllate frente a ella, con una punta en cada mano.",
                          "Con los brazos arriba y la banda tensa, baja los hombros.",
                          "Jala llevando los codos hacia las costillas hasta que las manos lleguen a los hombros.",
                          "Sube despacio sin dejar que la banda te jale."],
                  mistakes: "Arrodillarte tan cerca que la banda no tiene tensión arriba. Echarte hacia atrás para jalar. Soltar de golpe al subir.")
        case "single-arm-machine-row":
            Guide(detail: "Máquina · pecho en el cojín · un brazo a la vez", focus: "Espalda, parte media",
                  steps: ["Ajusta el asiento para que los mangos queden a la altura del pecho y apoya el pecho en el cojín.",
                          "Toma un mango con el brazo estirado; la otra mano se apoya en la máquina.",
                          "Jala llevando el codo atrás, pegado al cuerpo, hasta que la mano llegue a las costillas.",
                          "Regresa despacio. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso para ganar recorrido. Despegar el pecho del cojín. Jalar con la mano en vez de llevar el codo atrás.")
        case "machine-low-row":
            Guide(detail: "Máquina de palancas · mangos abajo · jalón hacia la cadera", focus: "Espalda, dorsales y parte media",
                  steps: ["Siéntate con el pecho en el cojín y los pies firmes; los mangos quedan abajo y al frente.",
                          "Toma los mangos con los brazos estirados y los hombros abajo.",
                          "Jala hacia la cadera llevando los codos atrás y pegados al cuerpo.",
                          "Regresa despacio hasta estirar los brazos."],
                  mistakes: "Despegar el pecho del cojín para jalar con el cuerpo. Subir los hombros. Soltar el peso de golpe al regresar.")
        case "wide-grip-cable-row":
            Guide(detail: "Polea baja · barra larga · codos abiertos", focus: "Espalda alta y deltoide posterior",
                  steps: ["Siéntate en la polea baja con la barra larga y tómala más abierta que los hombros, palmas abajo.",
                          "Espalda recta y pecho arriba, con los brazos estirados.",
                          "Jala la barra a la parte baja del pecho con los codos abiertos, juntando las escápulas.",
                          "Regresa despacio hasta estirar los brazos."],
                  mistakes: "Echarte hacia atrás para jalar con el cuerpo. Subir los hombros hacia las orejas. Doblar las muñecas.")
        case "seal-row":
            Guide(detail: "Barra · boca abajo en banco alto · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Acuéstate boca abajo en un banco alto, con la barra en el piso debajo de los hombros.",
                          "Toma la barra un poco más abierta que los hombros, con los brazos colgando.",
                          "Jala la barra hasta que toque la parte de abajo del banco, juntando las escápulas.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Levantar el pecho del banco para jalar. Usar un banco bajo: los discos chocan con el piso. Jalar solo con los brazos.")
        case "band-row":
            Guide(detail: "Banda anclada al frente · de pie · jalón horizontal", focus: "Espalda, parte media",
                  steps: ["Amarra la banda a un poste a la altura del pecho y toma una punta en cada mano.",
                          "Da pasos atrás hasta que la banda quede tensa con los brazos estirados.",
                          "Jala hacia el abdomen llevando los codos atrás y juntando las escápulas.",
                          "Regresa despacio sin dejar que la banda te jale."],
                  mistakes: "Pararte tan cerca que la banda queda floja. Echarte hacia atrás. Subir los hombros.")
        case "machine-pullover":
            Guide(detail: "Máquina · sentado · brazos de arriba hacia abajo", focus: "Espalda, dorsales",
                  steps: ["Ajusta el asiento para que los hombros queden alineados con el eje de la máquina y abróchate el cinturón.",
                          "Apoya los codos en los cojines con los brazos arriba de la cabeza.",
                          "Empuja con los codos hacia abajo en un arco hasta que la barra llegue al abdomen.",
                          "Sube despacio hasta sentir el estiramiento arriba."],
                  mistakes: "Empujar con las manos en vez de con los codos. Despegar la espalda del respaldo. Regresar de golpe.")
        case "machine-back-extension":
            Guide(detail: "Máquina · sentado · extensión de espalda", focus: "Espalda baja",
                  steps: ["Siéntate con la almohadilla a la altura de los omóplatos y los pies firmes; abróchate el cinturón.",
                          "Empieza con el torso inclinado al frente y el abdomen firme.",
                          "Empuja la almohadilla hacia atrás hasta que el torso quede derecho.",
                          "Regresa despacio al frente."],
                  mistakes: "Pasarte hacia atrás arqueando la espalda. Empujar con impulso. Usar tanto peso que la cadera se despega.")
        case "single-arm-machine-pulldown":
            Guide(detail: "Máquina de palancas · sentado · un brazo a la vez", focus: "Espalda, dorsales",
                  steps: ["Siéntate con los muslos bajo el rodillo y toma un mango arriba con el brazo estirado.",
                          "Baja el hombro antes de jalar.",
                          "Jala llevando el codo hacia la costilla hasta que la mano llegue al hombro.",
                          "Sube despacio. Termina las reps y cambia de lado."],
                  mistakes: "Girar el torso hacia el lado que jala. Echarte atrás. Soltar el peso de golpe al subir.")
        case "smith-deadlift":
            Guide(detail: "Smith · desde abajo · bisagra de cadera", focus: "Espalda, glúteos y femorales",
                  steps: ["Pon los seguros abajo y párate con la barra pegada a las espinillas, pies al ancho de la cadera.",
                          "Baja doblando cadera y rodillas, toma la barra y destrábala con la espalda recta.",
                          "Empuja el piso hasta quedar de pie, con la barra pegada a las piernas.",
                          "Baja por el mismo camino, cadera primero."],
                  mistakes: "Pararte lejos de la barra: la Smith baja recto y te jala al frente. Redondear la espalda. Echarte atrás arriba.")
        case "kettlebell-deadlift":
            Guide(detail: "Pesa rusa · entre los pies · bisagra de cadera", focus: "Espalda, glúteos y femorales",
                  steps: ["Párate con la pesa rusa en el piso entre los pies, que quedan al ancho de la cadera.",
                          "Baja la cadera atrás con la espalda recta y toma el asa con las dos manos.",
                          "Empuja el piso y sube hasta quedar de pie, apretando glúteos.",
                          "Baja por el mismo camino hasta que la pesa toque el piso."],
                  mistakes: "Redondear la espalda para alcanzar la pesa. Convertirlo en sentadilla. Jalar con los brazos.")
        case "gorilla-row":
            Guide(detail: "Pesas rusas · en el piso · alternando", focus: "Espalda, parte media",
                  steps: ["Pies más abiertos que los hombros y dos pesas rusas en el piso entre ellos.",
                          "Dobla cadera y rodillas con la espalda recta y toma una pesa con cada mano.",
                          "Jala una pesa hacia la cadera mientras la otra empuja contra el piso.",
                          "Bájala con control y repite con el otro brazo."],
                  mistakes: "Girar el torso al jalar. Redondear la espalda. Levantar la cadera conforme te cansas.")
        case "kneeling-single-arm-pulldown":
            Guide(detail: "Polea alta · media rodilla · un brazo", focus: "Dorsal, abdomen",
                  steps: ["Ponte de rodillas frente a la polea alta con la rodilla del lado que jala en el piso y el otro pie al frente.",
                          "Toma el estribo con el brazo estirado arriba.",
                          "Jala llevando el codo hacia la cadera, sin girar el tronco.",
                          "Regresa despacio hasta estirar el brazo."],
                  mistakes: "Inclinarse de lado para jalar. Subir el hombro hacia la oreja. Jalar con la mano en lugar del codo.")
        case "rope-straight-arm-pulldown":
            Guide(detail: "Polea alta · cuerda · brazos casi rectos", focus: "Dorsales",
                  steps: ["Pon la cuerda en la polea alta y tómala con los brazos estirados al frente.",
                          "Inclínate un poco al frente con la espalda recta.",
                          "Lleva la cuerda hacia los muslos sin doblar los codos y abre las manos al final.",
                          "Sube despacio hasta que los brazos queden a la altura de la cabeza."],
                  mistakes: "Doblar los codos y volverlo un jalón de tríceps. Mover el tronco para jalar. Subir de golpe.")
        case "reverse-grip-cable-row":
            Guide(detail: "Polea baja · barra recta · palmas arriba", focus: "Dorsales, bíceps",
                  steps: ["Engancha una barra recta en la polea baja y tómala con las palmas hacia arriba.",
                          "Siéntate con los pies en la plataforma y las rodillas un poco dobladas.",
                          "Jala la barra al ombligo con los codos pegados al cuerpo.",
                          "Regresa despacio hasta estirar los brazos sin redondear la espalda."],
                  mistakes: "Mecer el tronco atrás y adelante. Abrir los codos. Jalar con las muñecas dobladas.")
        case "wide-grip-barbell-row":
            Guide(detail: "Barra · inclinado · manos muy abiertas", focus: "Espalda alta, deltoide posterior",
                  steps: ["Toma la barra con las manos bastante más abiertas que los hombros.",
                          "Inclínate con la espalda recta y las rodillas un poco dobladas.",
                          "Jala la barra a la parte baja del pecho con los codos abiertos.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Enderezarse para subir la barra. Redondear la espalda. Subir los hombros hacia las orejas.")
        case "reverse-grip-db-row":
            Guide(detail: "Mancuernas · inclinado · palmas al frente", focus: "Dorsales, bíceps",
                  steps: ["Toma una mancuerna en cada mano con las palmas hacia el frente.",
                          "Inclínate con la espalda recta y las rodillas un poco dobladas.",
                          "Jala las mancuernas hacia la cadera con los codos pegados al cuerpo.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Enderezarse para subir. Abrir los codos. Usar impulso de las piernas.")
        case "feet-elevated-inverted-row":
            Guide(detail: "Peso corporal · talones en un banco · barra baja", focus: "Espalda alta, bíceps",
                  steps: ["Pon la barra a la altura de la cintura y un banco enfrente.",
                          "Cuélgate de la barra con los talones sobre el banco y el cuerpo recto.",
                          "Jala el pecho hacia la barra juntando los omóplatos.",
                          "Baja despacio hasta estirar los brazos."],
                  mistakes: "Dejar caer la cadera. Llevar la barbilla a la barra en lugar del pecho. Bajar de golpe.")
        case "snatch-grip-deadlift":
            Guide(detail: "Barra · manos casi en los discos", focus: "Espalda alta, espalda baja y glúteos",
                  steps: ["Toma la barra con las manos muy abiertas, casi junto a los discos.",
                          "Baja la cadera más que en el peso muerto normal, con el pecho arriba y la espalda plana.",
                          "Empuja el piso y sube la barra pegada a las piernas hasta quedar de pie.",
                          "Baja por el mismo camino."],
                  mistakes: "Redondear la espalda alta. Doblar los codos. Subir la cadera antes que los hombros.")
        default:
            nil
        }
    }
}
