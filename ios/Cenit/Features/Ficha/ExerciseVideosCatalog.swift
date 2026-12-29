// Generado: demostraciones sin voz de OPEX Fitness (OPEX Exercise Library), StrengthLog y PureGym, en ese orden, una por
// canal y hasta tres por ejercicio (378 videos en 195 de 212 ejercicios, con los de Free Exercise DB, 9 videos para 9 de los
// 35 de pecho y hombro, 20 para 18 de los 29 de espalda y brazos, 11 para 10 de los 12 de pierna y glúteo y 4 para 4 de los
// 10 de abdomen, cuerpo completo y cardio; en la tanda 16, variantes de agarre y postura, 13 para 13 de 30; en la tanda 15,
// de pecho, espalda, hombro y brazos, 17 para 15 de 38, más uno de StrengthLog para el peso muerto con déficit; en la tanda
// 17, de calentar y estirar, 17). Al 7 dic 2026, tras quitar los genéricos y los de 3 repetidos, son 524 videos en 330 de
// 534 ejercicios. Cada video se buscó por ejercicio en YouTube, se revisó que fuera el mismo ejercicio y la misma variante
// (agarre, equipo, posición; ante la duda, fuera) y su id se verificó con oEmbed (200, del canal correcto; 401 = no se deja
// insertar, fuera). En la revisión uno por uno de los 212 salieron 7 de otra variante: elevación frontal (era lateral a un
// brazo), sentadilla dividida (con barra), press francés y curl invertido (barra Z), predicador (de pie, barra recta), press
// de pie (sentada) y jalón en máquina (era la polea con barra). En la segunda revisión, ficha por ficha, salieron 11 más:
// hip thrust y a una pierna (en el piso, no en banco), plancha (alta, no en antebrazos), pantorrilla sentado (mancuerna en
// cajón, no máquina), curl invertido (mancuernas), pájaro en polea (a un brazo), curl concentrado y predicador con mancuerna
// (de pie), bicho muerto (con peso), peso muerto sumo (pies juntos) y patada de tríceps (de pie a dos brazos; la figura es a
// un brazo en el banco). Los mismos en español y en inglés: no hablan. El título va tal como está en YouTube (referencia
// para quien edite la lista; no se muestra). Para cambiarlo, edita la lista y corre `ExerciseVideosTests`.

extension ExerciseVideos {
    /// Los ejercicios cuyo orden no es OPEX → StrengthLog → PureGym, con el porqué.
    static let orderExceptions: [String: String] = [:]

    static let catalog: [String: [ExerciseVideo]] = [
        "ab-wheel": [
            ExerciseVideo(id: "4HZCJLM5wBk", title: "Ab Wheel Rollout", channel: .opex),
            ExerciseVideo(id: "9j3Lw5JP1S4", title: "Kneeling Ab Wheel Roll-Out: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "SBO5aFR09D4", title: "How To Do Ab Wheel Roll Outs", channel: .pureGym),
        ],
        "air-bike": [
            ExerciseVideo(id: "9fQN2SzWWwg", title: "Air Bike - Opex Exercise Library", channel: .opex),
        ],
        "alternating-db-bench-press": [
            ExerciseVideo(id: "-umNkuKth1U", title: "Alternating Dumbbell Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "SUiOgJhwPEg", title: "How To Do Alternating Dumbbell Chest Press", channel: .pureGym),
        ],
        "alternating-db-curl": [
            ExerciseVideo(id: "o2Tma5Cek48", title: "Alternating Dumbbell Curl - OPEX Exercise Library", channel: .opex),
        ],
        "alternating-db-shoulder-press": [
            ExerciseVideo(id: "ZjWq4wTEuSI", title: "Seated Alternating Dumbbell Press - OPEX Exercise Library", channel: .opex),
        ],
        "ankle-mobility": [
            ExerciseVideo(id: "SZZW2Wfzdos", title: "Ankle Mobility Drill - Opex Exercise Library", channel: .opex),
        ],
        "arnold-press": [
            ExerciseVideo(id: "90PYXT3kH7Q", title: "Seated Arnold Dumbbell Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "jeJttN2EWCo", title: "How To Do The Arnold Press", channel: .pureGym),
        ],
        "assisted-dip": [
            ExerciseVideo(id: "zQ9ELqwBgAE", title: "Assisted Dip Machine", channel: .opex),
        ],
        "assisted-pull-up": [
            ExerciseVideo(id: "ZAR5EiNq1rg", title: "Assisted Pull-Up Machine", channel: .opex),
            ExerciseVideo(id: "wFj808u2HWU", title: "How To Use The Assisted Pull Up Machine", channel: .pureGym),
        ],
        "b-stance-rdl": [
            ExerciseVideo(id: "RFuCfiMfJ1w", title: "Staggered Stance Dumbbell Romanian Deadlift - OPEX Exercise Library", channel: .opex),
        ],
        "back-extension": [
            ExerciseVideo(id: "FIqVInU54Rg", title: "Roman Chair Hip Extension", channel: .opex),
            ExerciseVideo(id: "rWeVENnLagg", title: "Back Extension: Demonstration", channel: .strengthLog),
        ],
        "ball-crunch": [
            ExerciseVideo(id: "O4d3kd1ZLyc", title: "How To Do Swiss Ball Crunches", channel: .pureGym),
        ],
        "ball-leg-curl": [
            ExerciseVideo(id: "rqRQJ2ji3qw", title: "How To Do Swiss Ball Hamstring Curls", channel: .pureGym),
        ],
        "band-assisted-pull-up": [
            ExerciseVideo(id: "JpsiZGnlQ_4", title: "How To Do Banded Pull Ups", channel: .pureGym),
        ],
        "band-curl": [
            ExerciseVideo(id: "0hZboUNuogA", title: "Banded Bicep Curl", channel: .opex),
        ],
        "band-glute-kickback": [
            ExerciseVideo(id: "oZ87xNLf0eI", title: "Banded Donkey Kickbacks", channel: .opex),
        ],
        "band-hip-abduction": [
            ExerciseVideo(id: "D-OkklpFY18", title: "Seated Band Hip Abduction", channel: .opex),
        ],
        "band-lat-pulldown": [
            ExerciseVideo(id: "MDAk3N1wEfI", title: "Banded Lat Pulldown - OPEX Exercise Library", channel: .opex),
        ],
        "band-lateral-walk": [
            ExerciseVideo(id: "pzQ2M_iY0D8", title: "Banded Lateral Walks", channel: .opex),
            ExerciseVideo(id: "YCQ_-_dJYS4", title: "Lateral Walk With Band: Demonstration", channel: .strengthLog),
        ],
        "band-overhead-extension": [
            ExerciseVideo(id: "8GVCO0oklnI", title: "Banded Overhead Tricep Extension", channel: .opex),
        ],
        "band-pull-apart": [
            ExerciseVideo(id: "pASXdGKh-nc", title: "Band Pull Apart - Opex Exercise Library", channel: .opex),
            ExerciseVideo(id: "9v_aDcAszDU", title: "Band Pull Apart: Demonstration", channel: .strengthLog),
        ],
        "band-pushdown": [
            ExerciseVideo(id: "rdEIMo7EKyA", title: "Banded Tricep Pushdown", channel: .opex),
        ],
        "band-row": [
            ExerciseVideo(id: "j7ABJGauUEk", title: "Banded Row - OPEX Exercise Library", channel: .opex),
        ],
        "barbell-curl": [
            ExerciseVideo(id: "arUUE_4-boQ", title: "Barbell Curl - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "v_rZqV01aiY", title: "Barbell Curl: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "N5x5M1x1Gd0", title: "How To Do A Barbell Bicep Curl", channel: .pureGym),
        ],
        "barbell-front-raise": [
            ExerciseVideo(id: "IbvHtKMEyLY", title: "Barbell Front Raise: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "_od0CCC6DEM", title: "How To Do A Barbell Front Raise", channel: .pureGym),
        ],
        "barbell-lunge": [
            ExerciseVideo(id: "Z6i2IQqTuU0", title: "Barbell Lunge - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "QPI0VymY6tA", title: "Barbell Lunge: Demonstration", channel: .strengthLog),
        ],
        "barbell-overhead-extension": [
            ExerciseVideo(id: "74_p83cv9UU", title: "Barbell Standing Triceps Extension: Demonstration", channel: .strengthLog),
        ],
        "barbell-pullover": [
            ExerciseVideo(id: "E4NQ5DfqwbU", title: "Barbell Pullover", channel: .opex),
        ],
        "barbell-row": [
            ExerciseVideo(id: "9Gf-Ourup_k", title: "Bent Over Barbell Row - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "Tul-gc5acrE", title: "Barbell Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "FsK19s8eGFs", title: "How To Do A Barbell Bent Over Row", channel: .pureGym),
        ],
        "barbell-shrug": [
            ExerciseVideo(id: "3YOpdKxHaBs", title: "Barbell Shrug: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "larn3Asl6oM", title: "How To Do Barbell Shrugs", channel: .pureGym),
        ],
        "barbell-thruster": [
            ExerciseVideo(id: "pXi8OuQcVxs", title: "Thruster - OPEX Exercise Library", channel: .opex),
        ],
        "battle-ropes": [
            ExerciseVideo(id: "4aT3IyKOo5M", title: "Battling Ropes", channel: .opex),
            ExerciseVideo(id: "ZujykKeVZpM", title: "Battlerope exercise - alternating waves", channel: .pureGym),
        ],
        "behind-neck-press": [
            ExerciseVideo(id: "gFQXS-Pty0I", title: "Behind the Neck Press: Demonstration", channel: .strengthLog),
        ],
        "behind-neck-pulldown": [
            ExerciseVideo(id: "DxghKtN-bSM", title: "Behind the Neck Cable Lat Pulldown", channel: .opex),
        ],
        "belt-squat": [
            ExerciseVideo(id: "qcM16Goe0wQ", title: "Belt Squat - OPEX Exercise Library", channel: .opex),
        ],
        "bench-dip": [
            ExerciseVideo(id: "yvAzWxRsnqU", title: "Bench Dip", channel: .opex),
            ExerciseVideo(id: "qrS6aa0aQ9I", title: "How To Do A Bodyweight Tricep Dip", channel: .pureGym),
        ],
        "bench-press": [
            ExerciseVideo(id: "ejI1Nlsul9k", title: "Barbell Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "BNSxyxdTppY", title: "Bench Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "CjHIKDQ4RQo", title: "How To Do A Barbell Bench Press Correctly", channel: .pureGym),
        ],
        "bent-over-db-row": [
            ExerciseVideo(id: "aVH_cG4UISc", title: "Bent Over Dumbbell Row", channel: .opex),
            ExerciseVideo(id: "6gvmcqr226U", title: "How To Do A Dumbbell Bent Over Row", channel: .pureGym),
        ],
        "bicycle-crunch": [
            ExerciseVideo(id: "wnuLak2onoA", title: "AB EXERCISE - How to do a bicycle crunch", channel: .pureGym),
        ],
        "bike": [
            ExerciseVideo(id: "X-pLl6Z1nLk", title: "Spin Bike", channel: .opex),
        ],
        "bird-dog": [
            ExerciseVideo(id: "FWjz8ozyVq8", title: "2 Point Bird Dog", channel: .opex),
        ],
        "bodyweight-squat": [
            ExerciseVideo(id: "iiKn5FiVUjI", title: "Air Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "jXZ1NzwmCx4", title: "Air Squat: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "l83R5PblSMA", title: "Leg exercise - How to bodyweight squat", channel: .pureGym),
        ],
        "box-jump": [
            ExerciseVideo(id: "W5QzqIbEWvk", title: "Box Jump Step Down - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "k7dmYdknbac", title: "How To Do Box Jumps", channel: .pureGym),
        ],
        "box-squat": [
            ExerciseVideo(id: "eInxVS3h7fc", title: "Box Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "_fMTOsnkVoI", title: "Box Squat: Demonstration", channel: .strengthLog),
        ],
        "broad-jump": [
            ExerciseVideo(id: "uhz-ia-2UcM", title: "How To Do Broad Jumps", channel: .pureGym),
        ],
        "bulgarian-split-squat": [
            ExerciseVideo(id: "3fxmRoIE_fk", title: "Rear Foot Elevated Split Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "AMc0nFSWLfY", title: "Bulgarian Split Squat: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "TEXl2b3__S4", title: "How To Do Bulgarian Split Squats", channel: .pureGym),
        ],
        "burpee": [
            ExerciseVideo(id: "1yPltRIm59E", title: "How To Do Burpees", channel: .pureGym),
        ],
        "cable-chest-press": [
            ExerciseVideo(id: "wvQCsEBkEZ8", title: "Cable Chest Press", channel: .opex),
            ExerciseVideo(id: "a2q1N6DYiBE", title: "Cable Chest Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "sh92B-_2O48", title: "How To Do A Cable Chest Press", channel: .pureGym),
        ],
        "cable-crunch": [
            ExerciseVideo(id: "2ndlUfl5JPo", title: "Kneeling Cable Crunch", channel: .opex),
            ExerciseVideo(id: "NkrCjGwuY0Q", title: "Cable Crunch: Demonstration", channel: .strengthLog),
        ],
        "cable-curl": [
            ExerciseVideo(id: "h9DPY5pCaGA", title: "Cable Curl", channel: .opex),
            ExerciseVideo(id: "xk8awSrZCsk", title: "Cable Curl With Handle: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "GNlopToAZyg", title: "How To Do A Cable Curl", channel: .pureGym),
        ],
        "cable-external-rotation": [
            ExerciseVideo(id: "3DMyOwvPbIE", title: "Cable Single Arm External Rotation", channel: .opex),
        ],
        "cable-fly": [
            ExerciseVideo(id: "jtkaC-mq1Xk", title: "Cable Fly - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "pJDbn8Kyx0o", title: "Standing Cable Chest Fly: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "QcTcWpkn_bw", title: "How To Do A Cable Fly/ Cable Crossover", channel: .pureGym),
        ],
        "cable-front-raise": [
            ExerciseVideo(id: "vtH93qBItdk", title: "How To Do A Cable Front Raise", channel: .pureGym),
        ],
        "cable-hammer-curl": [
            ExerciseVideo(id: "nv27NqhllOc", title: "Cable Curl With Rope: Demonstration", channel: .strengthLog),
        ],
        "cable-hip-abduction": [
            ExerciseVideo(id: "WLwzA9S2aek", title: "Cable Hip Abduction", channel: .opex),
        ],
        "cable-hip-adduction": [
            ExerciseVideo(id: "bXVULr7JZ-k", title: "Cable Hip Adduction", channel: .opex),
        ],
        "cable-kickback": [
            ExerciseVideo(id: "iElJ4Ngx--k", title: "Cable Glute Kickback", channel: .opex),
            ExerciseVideo(id: "SqO-VUEak2M", title: "How To Do Cable Kickbacks", channel: .pureGym),
        ],
        "cable-kickback-triceps": [
            ExerciseVideo(id: "c8_a-jjTrOo", title: "Cable Tricep Kickback", channel: .opex),
        ],
        "cable-lateral-raise": [
            ExerciseVideo(id: "dQPTeeqgJqA", title: "Cable Lateral Raise", channel: .opex),
            ExerciseVideo(id: "sfCS2pJbPjs", title: "Cable Lateral Raise: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Z5FA9aq3L6A", title: "How To Do Cable Lateral Raises", channel: .pureGym),
        ],
        "cable-pull-through": [
            ExerciseVideo(id: "A30YKvpWGu4", title: "Cable Pull Through", channel: .opex),
            ExerciseVideo(id: "-scTA_Qz5Kk", title: "Cable Pull Through: Demonstration", channel: .strengthLog),
        ],
        "cable-rear-delt-fly": [
            ExerciseVideo(id: "qDnwFycUW0I", title: "Cable Reverse Fly", channel: .opex),
        ],
        "cable-reverse-curl": [
            ExerciseVideo(id: "0E5Itn9tw6A", title: "Cable Reverse Curl", channel: .opex),
        ],
        "cable-woodchop": [
            ExerciseVideo(id: "KnbgKcvOG_c", title: "High to Low Cable Oblique Rotation", channel: .opex),
        ],
        "calf-raise": [
            ExerciseVideo(id: "Lpu-WNNU_J4", title: "Standing Calf Raise: Demonstration", channel: .strengthLog),
        ],
        "captains-chair-knee-raise": [
            ExerciseVideo(id: "zgM7LhKHUvw", title: "Captain's Chair Knee Tucks", channel: .opex),
        ],
        "cat-cow": [
            ExerciseVideo(id: "CE_5RWjFA3Q", title: "How To Do Cat Cow Stretch", channel: .pureGym),
        ],
        "chest-dip": [
            ExerciseVideo(id: "2HYAeF6o7Bc", title: "How To Do Chest Dips", channel: .pureGym),
        ],
        "chest-supported-row": [
            ExerciseVideo(id: "0-DXJiceG-0", title: "Chest Supported Incline Dumbbell Row - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "Nx0TzjgsI-0", title: "How To Do An Incline Dumbbell Row", channel: .pureGym),
        ],
        "child-pose": [
            ExerciseVideo(id: "RCUdObTyByg", title: "Child's Pose", channel: .opex),
        ],
        "chin-up": [
            ExerciseVideo(id: "QGSYnup3-u4", title: "Supinated Pull Up", channel: .opex),
            ExerciseVideo(id: "SwoU7P34ah4", title: "Chin-Up: Demonstration", channel: .strengthLog),
        ],
        "clamshell": [
            ExerciseVideo(id: "InAOx0qA9EE", title: "Banded Clamshell", channel: .opex),
        ],
        "clap-push-up": [
            ExerciseVideo(id: "zmQ3D6BKyqE", title: "Clapping Push Up - OPEX Exercise Library", channel: .opex),
        ],
        "close-grip-bench-press": [
            ExerciseVideo(id: "CGqKy5wiY8o", title: "Close Grip Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "3VJSRC-sdX0", title: "Close-Grip Bench Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "DzA2xZhDGeo", title: "How To Do A Close Grip Barbell Bench Press", channel: .pureGym),
        ],
        "close-grip-incline-press": [
            ExerciseVideo(id: "wbI4qof1454", title: "Incline Close Grip Bench Press - OPEX Exercise Library", channel: .opex),
        ],
        "close-grip-lat-pulldown": [
            ExerciseVideo(id: "gNFMkFL5yPQ", title: "V-Bar Cable Lat Pulldown Machine", channel: .opex),
            ExerciseVideo(id: "IjoFCmLX7z0", title: "How To Do A Close Grip Lat Pulldown", channel: .pureGym),
        ],
        "cobra-stretch": [
            ExerciseVideo(id: "YYudWYM5Q9g", title: "How To Do Cobra Pose", channel: .pureGym),
        ],
        "concentration-curl": [
            ExerciseVideo(id: "BrcG1p2zCs8", title: "Concentration Curl: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "llD6MImgqe8", title: "How To Do Concentration Curls", channel: .pureGym),
        ],
        "copenhagen-plank": [
            ExerciseVideo(id: "tKb76R21AfM", title: "Copenhagen Plank", channel: .opex),
        ],
        "cossack-squat": [
            ExerciseVideo(id: "51slmzoEVt8", title: "How To Do A Cossack Squat", channel: .pureGym),
        ],
        "crunch": [
            ExerciseVideo(id: "pi_awgVqas8", title: "Crunch: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "NnVhqMQRvmM", title: "AB EXERCISE - How to do an abdominal crunch (ab crunch)", channel: .pureGym),
        ],
        "curtsy-lunge": [
            ExerciseVideo(id: "2EyH9MN7hYE", title: "How To Do A Curtsy Lunge", channel: .pureGym),
        ],
        "db-bench-press": [
            ExerciseVideo(id: "ZaDlbm8E8Tg", title: "Dumbbell Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "NsIP6ENKj4o", title: "Dumbbell Chest Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "AduT4Eq-iP0", title: "How To Do A Dumbbell Bench Press", channel: .pureGym),
        ],
        "db-calf-raise": [
            ExerciseVideo(id: "ADIDoYt_ko4", title: "Dumbbell Standing Calf Raise", channel: .opex),
        ],
        "db-curl": [
            ExerciseVideo(id: "l1tXK8CzxB4", title: "Dumbbell Curl - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "qSUIP-3-JEs", title: "Dumbbell Curl: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "MtXdEcW3Eog", title: "How To Double Arm Curl (Dumbbell Bicep Curl)", channel: .pureGym),
        ],
        "db-deadlift": [
            ExerciseVideo(id: "zfuc5ynsTlc", title: "Dumbbell Deadlift - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "eh76UANb4jQ", title: "Dumbbell Deadlift: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "plb5jEO4Unw", title: "COMPOUND EXERCISES - How to do a Dumbbell Deadlift", channel: .pureGym),
        ],
        "db-floor-press": [
            ExerciseVideo(id: "jjlekYs1cfQ", title: "Dumbbell Floor Press - OPEX Exercise Library", channel: .opex),
        ],
        "db-fly": [
            ExerciseVideo(id: "AVIBmE5iQrQ", title: "Dumbbell Neutral Grip Fly  - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "8feKOJ5LQag", title: "Dumbbell Chest Fly: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Nhvz9EzdJ4U", title: "How To Do A Dumbbell Chest Fly", channel: .pureGym),
        ],
        "db-hip-thrust": [
            ExerciseVideo(id: "LxdfGyNBuRU", title: "Shoulders Elevated Dumbbell Hip Thrust", channel: .opex),
            ExerciseVideo(id: "ETnhBWeWK74", title: "How To Do A Dumbbell Hip Thrust", channel: .pureGym),
        ],
        "db-overhead-extension": [
            ExerciseVideo(id: "7h3lG2WnLXg", title: "Single Dumbbell Overhead Tricep Extension - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "b25Vois6K0c", title: "Dumbbell Standing Triceps Extension: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "9wxRhONFsRA", title: "How To Do An Overhead Tricep Extension", channel: .pureGym),
        ],
        "db-preacher-curl": [
            ExerciseVideo(id: "zuEfTs3R3yo", title: "Dumbbell Preacher Curl", channel: .opex),
        ],
        "db-pullover": [
            ExerciseVideo(id: "CSkSflHdC3A", title: "Dumbbell Pullover", channel: .opex),
            ExerciseVideo(id: "AFOt9rDozwg", title: "Dumbbell Pullover: Demonstration", channel: .strengthLog),
        ],
        "db-push-press": [
            ExerciseVideo(id: "oGw5Udj0uTo", title: "Dumbbell Push Press  - OPEX Exercise Library", channel: .opex),
        ],
        "db-reverse-curl": [
            ExerciseVideo(id: "hUA-fIpM7nA", title: "Dumbbell Reverse Curl - OPEX Exercise Library", channel: .opex),
        ],
        "db-romanian-deadlift": [
            ExerciseVideo(id: "6USOovx8pYI", title: "Dumbbell Romanian Deadlift  - OPEX Exercise Library", channel: .opex),
        ],
        "db-row": [
            ExerciseVideo(id: "iLhwICt4R9A", title: "Dumbbell Three Point Row", channel: .opex),
            ExerciseVideo(id: "-uD0DKGM92o", title: "Dumbbell Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "ZRSGpBUVcNw", title: "How To Do Single Arm Dumbbell Rows", channel: .pureGym),
        ],
        "db-shoulder-press": [
            ExerciseVideo(id: "RgkzQ008m3I", title: "Seated Dumbbell Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "SSXS4Z8OkCg", title: "Seated Dumbbell Shoulder Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "TsduLWuhlFM", title: "How To Do A Seated Shoulder Press", channel: .pureGym),
        ],
        "db-shrug": [
            ExerciseVideo(id: "sWeYG_I5HA4", title: "Dumbbell Shrug: Demonstration", channel: .strengthLog),
        ],
        "db-skull-crusher": [
            ExerciseVideo(id: "jO2Jl9eZpXk", title: "Dumbbell Skull Crusher - OPEX Exercise Library", channel: .opex),
        ],
        "db-squat": [
            ExerciseVideo(id: "-aaCfYUC5Dg", title: "Suitcase Dumbbell Squat", channel: .opex),
            ExerciseVideo(id: "c_r6jcSE9sg", title: "Dumbbell Squat: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "3zOtNKXkyt0", title: "How To Do Suitcase Squats", channel: .pureGym),
        ],
        "db-thruster": [
            ExerciseVideo(id: "sLIswEpOHng", title: "Dumbbell Thruster", channel: .opex),
        ],
        "db-upright-row": [
            ExerciseVideo(id: "Rd5AsxOGqss", title: "How To Do Dumbbell Upright Rows", channel: .pureGym),
        ],
        "dead-bug": [
            ExerciseVideo(id: "-VykQ1HD0Vw", title: "Alternating Dead Bug", channel: .opex),
        ],
        "dead-hang": [
            ExerciseVideo(id: "0Bx_Ap7-EwU", title: "Dead Hang", channel: .opex),
        ],
        "deadlift": [
            ExerciseVideo(id: "TN3DHmd1Fe8", title: "Conventional Deadlift - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "9w_1YdDdotQ", title: "How to Deadlift: Demonstration", channel: .strengthLog),
        ],
        "decline-crunch": [
            ExerciseVideo(id: "dVO_yOfvp3A", title: "Decline Crunch", channel: .opex),
        ],
        "decline-db-press": [
            ExerciseVideo(id: "2B6WxyLaIrE", title: "Decline Dumbbell Bench Press", channel: .opex),
            ExerciseVideo(id: "4R_GwRhG0rY", title: "How To Decline Dumbbell Press", channel: .pureGym),
        ],
        "decline-press": [
            ExerciseVideo(id: "Qr9dglKXQyQ", title: "Decline Barbell Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "cydpcLmdXx0", title: "Decline Bench Press: Demonstration", channel: .strengthLog),
        ],
        "deep-squat-hold": [
            ExerciseVideo(id: "xNr6yCl7fUw", title: "Deep Squat Pose", channel: .opex),
        ],
        "deficit-deadlift": [
            ExerciseVideo(id: "b_uwLgvm6P0", title: "Deficit Deadlift - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "giVnMLj3R2g", title: "Deficit Deadlift: Demonstration", channel: .strengthLog),
        ],
        "deficit-reverse-lunge": [
            ExerciseVideo(id: "bwzHxx3Aorc", title: "Dumbbell Reverse Lunge from Riser", channel: .opex),
        ],
        "deficit-sumo-squat": [
            ExerciseVideo(id: "0XtCtWGKeQ4", title: "Dumbbell Sumo Deficit Squat", channel: .opex),
        ],
        "diamond-push-up": [
            ExerciseVideo(id: "d-HOjHGRq-o", title: "Diamond Push Up - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "K8bKxVcwjrk", title: "How To Do A Diamond Push up", channel: .pureGym),
        ],
        "dips": [
            ExerciseVideo(id: "_YAwqEDgURk", title: "Strict Dip", channel: .opex),
            ExerciseVideo(id: "3ngPQ8gGcdE", title: "Bar Dips: Demonstration", channel: .strengthLog),
        ],
        "downward-dog": [
            ExerciseVideo(id: "iQaUD_hUauE", title: "Downward Dog", channel: .opex),
        ],
        "drag-curl": [
            ExerciseVideo(id: "ZHa0OAcn7Bc", title: "Barbell Drag Curl - OPEX Exercise Library", channel: .opex),
        ],
        "elliptical": [
            ExerciseVideo(id: "psRxzg77gos", title: "Elliptical", channel: .opex),
        ],
        "ez-bar-curl": [
            ExerciseVideo(id: "-gSM-kqNlUw", title: "EZ Bar Curl - OPEX Exercise Library", channel: .opex),
        ],
        "ez-bar-skull-crusher": [
            ExerciseVideo(id: "eluOhtYkm-0", title: "EZ Bar Skull Crusher - OPEX Exercise Library", channel: .opex),
        ],
        "ez-bar-spider-curl": [
            ExerciseVideo(id: "OsdiiEDwXU4", title: "Chest Supported EZ Bar Curl", channel: .opex),
        ],
        "ez-reverse-curl": [
            ExerciseVideo(id: "O2nSoaUSGUQ", title: "Reverse EZ Bar Curl - OPEX Exercise Library", channel: .opex),
        ],
        "face-pull": [
            ExerciseVideo(id: "5ZC4LagfDQ4", title: "Cable Rope Face Pull", channel: .opex),
            ExerciseVideo(id: "C0XHJJ4dZQ4", title: "Face Pull: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "0Po47vvj9g4", title: "How To Do Cable Face Pulls", channel: .pureGym),
        ],
        "farmer-walk": [
            ExerciseVideo(id: "K4R8uc1x_OA", title: "Dumbbell Farmer's Carry", channel: .opex),
            ExerciseVideo(id: "8OtwXwrJizk", title: "How To Do A Farmer's Walk (Farmer's Carry)", channel: .pureGym),
        ],
        "feet-elevated-push-up": [
            ExerciseVideo(id: "QBlYp-EwHlo", title: "How To Do A Decline Push Up", channel: .pureGym),
        ],
        "feet-up-bench-press": [
            ExerciseVideo(id: "L-CG2_HCjag", title: "Feet-Up Bench Press: Demonstration", channel: .strengthLog),
        ],
        "floor-press": [
            ExerciseVideo(id: "YdiVxhxufG8", title: "Barbell Floor Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "APEWCbtc7kE", title: "Floor Press: Demonstration", channel: .strengthLog),
        ],
        "flutter-kicks": [
            ExerciseVideo(id: "5V4CETRga4E", title: "Flutter Kicks - OPEX Exercise Library", channel: .opex),
        ],
        "frog-pump": [
            ExerciseVideo(id: "hARsm2PT7dQ", title: "Frog Pump - OPEX Exercise Library", channel: .opex),
        ],
        "front-foot-elevated-split-squat": [
            ExerciseVideo(id: "OFmW8Re5Zos", title: "Dumbbell Front Foot Elevated Split Squat", channel: .opex),
        ],
        "front-raise": [
            ExerciseVideo(id: "E-E0EqERFBg", title: "Dumbbell Front Raise", channel: .opex),
            ExerciseVideo(id: "KKznqSegPQk", title: "Dumbbell Front Raise: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "zkP0MsTcIVU", title: "How To Do A Dumbbell Front Raise", channel: .pureGym),
        ],
        "front-squat": [
            ExerciseVideo(id: "ddJklKFk2yg", title: "Front Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "9-BWtewoUFA", title: "Front Squat: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Q1Ypb8ZNzI4", title: "How To Do A Barbell front squat", channel: .pureGym),
        ],
        "glute-bridge": [
            ExerciseVideo(id: "szgXdRA2R6Y", title: "Glute Bridge - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "tqp5XQPpTxY", title: "How To Do A Glute Bridge", channel: .pureGym),
        ],
        "glute-ham-raise": [
            ExerciseVideo(id: "HOwIfNzumPE", title: "Glute Ham Raise", channel: .opex),
        ],
        "goblet-squat": [
            ExerciseVideo(id: "pEGfGwp6IEA", title: "Goblet Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "qseFlRQg4po", title: "Goblet Squat: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "zBV3ceGyAxw", title: "How To Do A Goblet squat", channel: .pureGym),
        ],
        "good-morning": [
            ExerciseVideo(id: "2k5W4PTlCDw", title: "Good Morning - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "74PvBXThwUE", title: "Good Morning: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "nWyx81AfTos", title: "How To Do A Barbell Good Morning", channel: .pureGym),
        ],
        "gorilla-row": [
            ExerciseVideo(id: "DhxkHHRez7w", title: "Kettlebell Gorilla Row", channel: .opex),
        ],
        "hack-squat": [
            ExerciseVideo(id: "sw-5KcVZVk8", title: "Hack Squat Machine", channel: .opex),
            ExerciseVideo(id: "ZuVfT__ePcU", title: "Hack Squat Machine: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "scs5XcsZuc8", title: "How To Do Hack Squats On The Hack Squat Machine", channel: .pureGym),
        ],
        "half-kneeling-landmine-press": [
            ExerciseVideo(id: "rUPm5VK_XUk", title: "Landmine Half Kneeling Press", channel: .opex),
        ],
        "half-kneeling-pallof-press": [
            ExerciseVideo(id: "7JBR6JGE1hY", title: "Half Kneeling Cable Pallof Press", channel: .opex),
        ],
        "hammer-curl": [
            ExerciseVideo(id: "RIEMoYL_h1Y", title: "Dumbbell Hammer Curl - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "feCo95-Li_4", title: "Hammer Curl: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "B4RznoFvTl4", title: "How To Do Hammer Curls", channel: .pureGym),
        ],
        "hanging-knee-raise": [
            ExerciseVideo(id: "ACnl_apRkqU", title: "Hanging Knee Tuck", channel: .opex),
            ExerciseVideo(id: "uC78li-6HF8", title: "Hanging Knee Raise: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "O7iDA3ory-w", title: "How To Do Hanging Knee Raises", channel: .pureGym),
        ],
        "hanging-leg-raise": [
            ExerciseVideo(id: "2FxXXRH9p78", title: "Hanging Leg Raise: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Yrtvs-nEnk0", title: "How To Do Hanging Leg Raises", channel: .pureGym),
        ],
        "hanging-oblique-knee-raise": [
            ExerciseVideo(id: "sqDdHFC1KYk", title: "Hanging Oblique Raises", channel: .opex),
        ],
        "heel-elevated-goblet-squat": [
            ExerciseVideo(id: "TysYZ7rKhpM", title: "Cyclist Goblet Squat - OPEX Exercise Library", channel: .opex),
        ],
        "high-cable-crossover": [
            ExerciseVideo(id: "H4XsZz3JmJ8", title: "Top Down Cable Fly - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "hhruLxo9yZU", title: "How To Do A High to Low Cable Fly/ Cable Crossover", channel: .pureGym),
        ],
        "high-knees": [
            ExerciseVideo(id: "sTvekaq6vOU", title: "How To Do High Knees", channel: .pureGym),
        ],
        "high-plank": [
            ExerciseVideo(id: "1YfVEMsovOo", title: "High Plank", channel: .opex),
        ],
        "hip-90-90": [
            ExerciseVideo(id: "f_7qIPxw6nE", title: "How To Do 90 90 Hip Rotations", channel: .pureGym),
        ],
        "hip-abduction": [
            ExerciseVideo(id: "pVGCaMmxuEg", title: "Hip Abduction Machine", channel: .opex),
            ExerciseVideo(id: "RHP7HhCyu1s", title: "Hip Abduction Machine: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "G_8LItOiZ0Q", title: "How To Use The Seated Hip Abductor (Outer Thigh)", channel: .pureGym),
        ],
        "hip-adduction": [
            ExerciseVideo(id: "3DaEZ0Er6cU", title: "Hip Adduction Machine", channel: .opex),
            ExerciseVideo(id: "e8DZJq9ZEVk", title: "Hip Adduction Machine: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "CjAVezAggkI", title: "How To Use The Seated Thigh Adduction (Hip Adduction) Machine", channel: .pureGym),
        ],
        "hip-thrust": [
            ExerciseVideo(id: "vAQOovTka2g", title: "Hip Thrust: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "aweBS7K71l8", title: "How To Do A Barbell Hip Thrust", channel: .pureGym),
        ],
        "hollow-hold": [
            ExerciseVideo(id: "EsnM8eBtazU", title: "Hollow Body Hold - OPEX Exercise Library", channel: .opex),
        ],
        "horizontal-leg-press": [
            ExerciseVideo(id: "qCR9bN3G1t4", title: "How To Do A Seated Leg Press", channel: .pureGym),
        ],
        "inchworm": [
            ExerciseVideo(id: "6y2Gck-RREY", title: "Inchworms", channel: .opex),
            ExerciseVideo(id: "aFkv2m9FTGs", title: "How To Do Inch Worm Exercise", channel: .pureGym),
        ],
        "incline-barbell-press": [
            ExerciseVideo(id: "PZ7waXzAzZc", title: "Incline Barbell Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "gmbjooj5Zhs", title: "Incline Bench Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "2jFFCy8JBU8", title: "How To Do A Barbell Incline Bench Press", channel: .pureGym),
        ],
        "incline-cable-fly": [
            ExerciseVideo(id: "7SqnWtgrFZQ", title: "Incline Cable Fly - OPEX Exercise Library", channel: .opex),
        ],
        "incline-db-curl": [
            ExerciseVideo(id: "aG7CXiKxepw", title: "Incline Dumbbell Curl - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "t7hGvUmEaz0", title: "Incline Dumbbell Curl: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "XVQBeug_9LU", title: "How To Do Incline Bicep Curls", channel: .pureGym),
        ],
        "incline-db-fly": [
            ExerciseVideo(id: "P4xyOv4-RC4", title: "Incline Dumbbell Fly - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "JSDpq14vCZ8", title: "How To Do An Incline Dumbbell Fly", channel: .pureGym),
        ],
        "incline-db-press": [
            ExerciseVideo(id: "jMQA3XtJSgo", title: "Incline Dumbbell Bench Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "2fdlhmXmkw8", title: "Dumbbell Incline Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "oZVCBM9f8Eo", title: "How To Do A Dumbbell Incline Press", channel: .pureGym),
        ],
        "incline-hammer-curl": [
            ExerciseVideo(id: "1Z6XiaBxwHQ", title: "Incline Dumbbell Hammer Curl - OPEX Exercise Library", channel: .opex),
        ],
        "incline-machine-press": [
            ExerciseVideo(id: "ArMbAy4emuA", title: "Incline Chest Press Machine", channel: .opex),
        ],
        "incline-neutral-db-press": [
            ExerciseVideo(id: "g4tj2lnUgpM", title: "Incline Dumbbell Neutral Grip Bench Press - OPEX Exercise Library", channel: .opex),
        ],
        "incline-push-up": [
            ExerciseVideo(id: "E--Ls5QtFqI", title: "Incline Push Up on Bench", channel: .opex),
            ExerciseVideo(id: "yAbg3_pJKvw", title: "How To Do An Incline Push Up", channel: .pureGym),
        ],
        "incline-skull-crusher": [
            ExerciseVideo(id: "qZ1xBZ5IEQc", title: "EZ Bar Incline Skull Crusher", channel: .opex),
        ],
        "inverted-row": [
            ExerciseVideo(id: "vLjmIznRFZY", title: "Inverted Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "0AsxBmXeOIo", title: "How To Do Inverted Rows", channel: .pureGym),
        ],
        "jm-press": [
            ExerciseVideo(id: "qPyPCQnwsd8", title: "JM Press - OPEX Exercise Library", channel: .opex),
        ],
        "jump-rope": [
            ExerciseVideo(id: "FDwiTmxE_Qo", title: "Single Unders", channel: .opex),
            ExerciseVideo(id: "yXIy2ueZtmY", title: "How To Skip Rope (Single Unders)", channel: .pureGym),
        ],
        "jump-squat": [
            ExerciseVideo(id: "BRfxI2Es2lE", title: "How To Jump Squat", channel: .pureGym),
        ],
        "jumping-jacks": [
            ExerciseVideo(id: "ttVmvj88Zwc", title: "How To Do Jumping Jacks", channel: .pureGym),
        ],
        "jumping-lunge": [
            ExerciseVideo(id: "BR1A8T9SjIU", title: "Jump Lunge - OPEX Exercise Library", channel: .opex),
        ],
        "kb-floor-press": [
            ExerciseVideo(id: "HwRdHHhcZys", title: "Kettlebell Floor Press - OPEX Exercise Library", channel: .opex),
        ],
        "kb-rdl": [
            ExerciseVideo(id: "mVSgE9S0G4w", title: "Kettlebell Romanian Deadlift - OPEX Exercise Library", channel: .opex),
        ],
        "kb-sumo-squat": [
            ExerciseVideo(id: "WepILpVDm4Y", title: "Kettlebell Sumo Squat", channel: .opex),
        ],
        "kb-windmill": [
            ExerciseVideo(id: "l5bmgSHeSdI", title: "Kettlebell Windmill - OPEX Exercise Library", channel: .opex),
        ],
        "kettlebell-deadlift": [
            ExerciseVideo(id: "PXJpKhdN9PM", title: "Kettlebell Deadlift - OPEX Exercise Library", channel: .opex),
        ],
        "kettlebell-row": [
            ExerciseVideo(id: "l5qelXL5nfs", title: "Single Arm Kettlebell Row", channel: .opex),
        ],
        "kettlebell-swing": [
            ExerciseVideo(id: "8C56NDNZ1i4", title: "Russian Kettlebell Swing - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "osgLqsIKoDM", title: "Kettlebell Swing: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "1FjAoO5McVI", title: "How To Do A Kettlebell Swing (Two Handed)", channel: .pureGym),
        ],
        "knee-push-up": [
            ExerciseVideo(id: "8XQ-okb5NWE", title: "Knee Push Up", channel: .opex),
            ExerciseVideo(id: "cLTUXDu5uEQ", title: "Kneeling Push-up: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "X9sGmsGYYE0", title: "How To Press Up From Knees (Modified Press Up)", channel: .pureGym),
        ],
        "kneeling-hip-flexor-stretch": [
            ExerciseVideo(id: "iZ1eZBY4fwM", title: "How To Do Kneeling Lunge (Hip Flexor Stretch)", channel: .pureGym),
        ],
        "kneeling-quad-stretch": [
            ExerciseVideo(id: "dLnIM3KDReo", title: "How To Do A Kneeling Quad Stretch", channel: .pureGym),
        ],
        "landmine-press": [
            ExerciseVideo(id: "5KZF1xdgA-A", title: "Split Stance Landmine Press", channel: .opex),
            ExerciseVideo(id: "qPxvgth0dQQ", title: "How To Do A Single Arm Landmine Press", channel: .pureGym),
        ],
        "landmine-squat": [
            ExerciseVideo(id: "oTRl7p13XtY", title: "Landmine Goblet Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "YxaXaZxVcDU", title: "How To Do A Landmine Squat", channel: .pureGym),
        ],
        "lat-pulldown": [
            ExerciseVideo(id: "ShqtJk37UPM", title: "Cable Lat Pulldown", channel: .opex),
            ExerciseVideo(id: "3oKVLtxQQ6U", title: "Lat Pulldown With Pronated Grip: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "JGeRYIZdojU", title: "How To Do A Lat Pulldown", channel: .pureGym),
        ],
        "lateral-raise": [
            ExerciseVideo(id: "8aUc9snLOxU", title: "Dumbbell Lateral Raise", channel: .opex),
            ExerciseVideo(id: "ihEca_mm6zo", title: "Dumbbell Lateral Raise: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "z-kOn7flIZg", title: "How To Do Lateral Raises", channel: .pureGym),
        ],
        "leg-curl": [
            ExerciseVideo(id: "xKOyGU0AfOE", title: "Prone Hamstring Curl Machine", channel: .opex),
            ExerciseVideo(id: "SvBzpcYxS-E", title: "Lying Leg Curl: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "SbSNUXPRkc8", title: "How To Do A Lying Leg Curl (Prone Leg Curl)", channel: .pureGym),
        ],
        "leg-extension": [
            ExerciseVideo(id: "s1JfTvyWdTs", title: "Leg Extension Machine", channel: .opex),
            ExerciseVideo(id: "Suoh6oiNo-0", title: "Leg Extension: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "4ZDm5EbiFI8", title: "How To Do A Leg Extension", channel: .pureGym),
        ],
        "leg-press": [
            ExerciseVideo(id: "B8KqmwdomoU", title: "Leg Press Machine Press", channel: .opex),
            ExerciseVideo(id: "W_3H6OSbZ8E", title: "Leg Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "q4W4_VJbKW0", title: "How To Do A 45 Degree Leg Press", channel: .pureGym),
        ],
        "leg-press-calf-raise": [
            ExerciseVideo(id: "Oj-eQ4UGOAI", title: "Leg Press Machine Calf Raises", channel: .opex),
            ExerciseVideo(id: "dhRz1Ns60Zg", title: "How To Do Calf Raises On The Leg Press", channel: .pureGym),
        ],
        "low-bar-squat": [
            ExerciseVideo(id: "eh9XpiZgQnw", title: "Low Bar Back Squat - OPEX Exercise Library", channel: .opex),
        ],
        "low-cable-fly": [
            ExerciseVideo(id: "fhpgwNSdjH4", title: "Low Cable Fly - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "wnFEC_34Bls", title: "How To Do A Low Cable Crossover", channel: .pureGym),
        ],
        "lunge": [
            ExerciseVideo(id: "9gglI77Kzq8", title: "Dumbbell Lunge", channel: .opex),
            ExerciseVideo(id: "E7hKE6lDKMU", title: "Dumbbell Lunge: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "g8-Ge9S0aUw", title: "How To Do A Forward Lunge", channel: .pureGym),
        ],
        "lying-leg-raise": [
            ExerciseVideo(id: "HPXqFqBK728", title: "Lying Leg Raise: Demonstration", channel: .strengthLog),
        ],
        "lying-spinal-twist": [
            ExerciseVideo(id: "J2MIqEmQJxA", title: "Supine Twist", channel: .opex),
        ],
        "machine-chest-press": [
            ExerciseVideo(id: "dWV57ZLTQ4Y", title: "Machine Chest Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "CIykDiF4sfg", title: "How To Do A Seated Chest Press", channel: .pureGym),
        ],
        "machine-crunch": [
            ExerciseVideo(id: "iWXOKvQ46YQ", title: "Machine Crunch: Demonstration", channel: .strengthLog),
        ],
        "machine-high-row": [
            ExerciseVideo(id: "52Ij2d-xFYo", title: "Pronated High Row Machine", channel: .opex),
        ],
        "machine-hip-thrust": [
            ExerciseVideo(id: "rPN8AFz-PVc", title: "Hip Thrust Machine", channel: .opex),
            ExerciseVideo(id: "lltSvOW-wfI", title: "Hip Thrust Machine: Demonstration", channel: .strengthLog),
        ],
        "machine-lateral-raise": [
            ExerciseVideo(id: "5xxnifa_xd0", title: "Machine Lateral Raise: Demonstration", channel: .strengthLog),
        ],
        "machine-row": [
            ExerciseVideo(id: "Krq1dakeC-U", title: "Seated Row Machine Row", channel: .opex),
            ExerciseVideo(id: "0L59L1H_1-c", title: "Seated Machine Row: Demonstration", channel: .strengthLog),
        ],
        "machine-shoulder-press": [
            ExerciseVideo(id: "ago256sqP8E", title: "Shoulder Press Machine", channel: .opex),
            ExerciseVideo(id: "10R-V-C8KdA", title: "Machine Shoulder Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "GcY6TZxfS0k", title: "How To Use The Shoulder Press Machine", channel: .pureGym),
        ],
        "machine-shrug": [
            ExerciseVideo(id: "nDyC21LQKUk", title: "Machine Shrugs", channel: .opex),
        ],
        "meadows-row": [
            ExerciseVideo(id: "Pie3TyYQEQE", title: "Landmine Meadows Row", channel: .opex),
        ],
        "med-ball-slam": [
            ExerciseVideo(id: "DMrxbUgoZTg", title: "How To Do Medicine Ball Slams", channel: .pureGym),
        ],
        "mountain-climber": [
            ExerciseVideo(id: "kLh-uczlPLg", title: "How To Do Mountain Climbers", channel: .pureGym),
        ],
        "negative-pull-up": [
            ExerciseVideo(id: "jBSMDqs7OzM", title: "How To Do Negative Pull Ups", channel: .pureGym),
        ],
        "neutral-grip-db-press": [
            ExerciseVideo(id: "Q7omzf7Bt1I", title: "Dumbbell Neutral Grip Bench Press  - OPEX Exercise Library", channel: .opex),
        ],
        "neutral-grip-lat-pulldown": [
            ExerciseVideo(id: "RMvSbvaoVG4", title: "Neutral Grip Lat Pulldown", channel: .opex),
        ],
        "neutral-grip-pull-up": [
            ExerciseVideo(id: "cd_38C6LuvY", title: "Neutral Grip Pull-Up", channel: .opex),
        ],
        "nordic-curl": [
            ExerciseVideo(id: "Wo746janD2E", title: "How To Do Nordic Curls", channel: .pureGym),
        ],
        "one-arm-db-overhead-extension": [
            ExerciseVideo(id: "lUKXtm-i21U", title: "Single Arm Dumbbell Overhead Tricep Extension - OPEX Exercise Library", channel: .opex),
        ],
        "overhead-press": [
            ExerciseVideo(id: "I7ND5OficOo", title: "Strict Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "j7vm7jh4pRg", title: "Overhead Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Y0Bxr57uPbk", title: "How To Do A Barbell Shoulder Press", channel: .pureGym),
        ],
        "overhead-triceps-extension": [
            ExerciseVideo(id: "MHZtr8HfLHk", title: "Overhead Tricep Cable Extension - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "U_qMtEvHuQM", title: "Cable Rope Overhead Triceps Extension: Demonstration", channel: .strengthLog),
        ],
        "overhead-triceps-stretch": [
            ExerciseVideo(id: "cPTrm13hSSo", title: "How To Do Overhead Tricep Stretch", channel: .pureGym),
        ],
        "pallof-press": [
            ExerciseVideo(id: "syYBcVbEAFk", title: "Cable Standing Pallof Press", channel: .opex),
            ExerciseVideo(id: "HXrLaqNIkTs", title: "How To Do A Pallof Press", channel: .pureGym),
        ],
        "pause-deadlift": [
            ExerciseVideo(id: "1YfneV5SoHk", title: "Pause Deadlift: Demonstration", channel: .strengthLog),
        ],
        "pause-squat": [
            ExerciseVideo(id: "lqflf3ophJw", title: "Paused Back Squat", channel: .opex),
            ExerciseVideo(id: "6HjUsvToCXw", title: "Pause Squat: Demonstration", channel: .strengthLog),
        ],
        "pec-deck": [
            ExerciseVideo(id: "X3Nj2ZPwW04", title: "Chest Fly Machine", channel: .opex),
            ExerciseVideo(id: "aAhOVbIGYfE", title: "Pec Deck: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "eGjt4lk6g34", title: "How To Use The Chest Fly Machine", channel: .pureGym),
        ],
        "pendlay-row": [
            ExerciseVideo(id: "cosDas3E5ok", title: "Pendlay Row - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "QUvmdIlISVA", title: "Pendlay Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Wv7f0uIKh8o", title: "How To Do A Pendlay Row", channel: .pureGym),
        ],
        "pigeon-stretch": [
            ExerciseVideo(id: "wePPX_zzYKY", title: "How To Do Pigeon Pose Stretch", channel: .pureGym),
        ],
        "pike-push-up": [
            ExerciseVideo(id: "9NLyrC2joJs", title: "How To Do A Pike Push up", channel: .pureGym),
        ],
        "pistol-squat": [
            ExerciseVideo(id: "D934zSaVtU0", title: "Pistol Squat - OPEX Exercise Library", channel: .opex),
        ],
        "plank": [
            ExerciseVideo(id: "q4rDeHYMcIg", title: "How To Do A Plank", channel: .pureGym),
        ],
        "plank-up-down": [
            ExerciseVideo(id: "56vUOad6Irs", title: "How To Do A Plank To Push Up", channel: .pureGym),
        ],
        "plate-pinch": [
            ExerciseVideo(id: "jFTV3DQf3HE", title: "How To Do Plate Pinches", channel: .pureGym),
        ],
        "power-clean": [
            ExerciseVideo(id: "e8TpDdMYq4Y", title: "Power Clean", channel: .opex),
            ExerciseVideo(id: "slFKCavMLYs", title: "Power Clean: Demonstration", channel: .strengthLog),
        ],
        "preacher-curl": [
            ExerciseVideo(id: "dgaJQXa0kbg", title: "EZ Bar Preacher Curl", channel: .opex),
            ExerciseVideo(id: "Zbs3ko8ycyg", title: "How To Do Preacher Curls", channel: .pureGym),
        ],
        "pull-up": [
            ExerciseVideo(id: "jgFel4wZl3I", title: "Strict Pull Up - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "ivej7xcU5Cw", title: "Pull-Up: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "PHdHnZcbsB8", title: "How To Do Pull Ups", channel: .pureGym),
        ],
        "push-press": [
            ExerciseVideo(id: "MmjM11GJPAM", title: "Push Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "vtclOxtjA6E", title: "Push Press: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "HKx22sWywxc", title: "How To Do A Barbell Push Press", channel: .pureGym),
        ],
        "push-up": [
            ExerciseVideo(id: "Ql8PKKsDE70", title: "Push Up - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "kMpIVIMK2UA", title: "Push-ups: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "Env8gAr_QnE", title: "How To Do Press Ups", channel: .pureGym),
        ],
        "quadruped-glute-kickback": [
            ExerciseVideo(id: "EtSJ8rwm5M8", title: "How To Do Donkey Kicks", channel: .pureGym),
        ],
        "rack-pull": [
            ExerciseVideo(id: "_u6dwwYIsx0", title: "Rack Pull: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "9vYBWV5OeKg", title: "How To Do A Rack Pull", channel: .pureGym),
        ],
        "rear-delt-fly": [
            ExerciseVideo(id: "aiH8Xf6ZlwE", title: "Reverse Dumbbell Flyes: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "nlkF7_2O_Lw", title: "How To Do A Rear Delt Fly", channel: .pureGym),
        ],
        "renegade-row": [
            ExerciseVideo(id: "gi1EwrDbgJo", title: "Renegade Row - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "Q28cLuweLv4", title: "How To Do A Renegade Row", channel: .pureGym),
        ],
        "reverse-crunch": [
            ExerciseVideo(id: "XY8KzdDcMFg", title: "How To Do A Reverse Crunch", channel: .pureGym),
        ],
        "reverse-grip-barbell-row": [
            ExerciseVideo(id: "ribtD2d8cs4", title: "Supinated Bent Over Barbell Row - OPEX Exercise Library", channel: .opex),
        ],
        "reverse-grip-bench-press": [
            ExerciseVideo(id: "wHqNjY4GMRk", title: "Supinated Bench Press - OPEX Exercise Library", channel: .opex),
        ],
        "reverse-grip-cable-row": [
            ExerciseVideo(id: "GZumszPEXM0", title: "Supinated Seated cable Row", channel: .opex),
        ],
        "reverse-grip-lat-pulldown": [
            ExerciseVideo(id: "hG__5-oll9E", title: "Supinated Cable Lat Pulldown Machine", channel: .opex),
            ExerciseVideo(id: "CUAckgb2cGo", title: "Lat Pulldown With Supinated Grip: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "SNiwpA13ZLU", title: "How To Do A Reverse Grip Lat Pulldown", channel: .pureGym),
        ],
        "reverse-grip-pushdown": [
            ExerciseVideo(id: "b2JFJM6NEeo", title: "Straight Bar Reverse Tricep Pushdown", channel: .opex),
        ],
        "reverse-hyperextension": [
            ExerciseVideo(id: "moEsmKHvevc", title: "Reverse Hyper", channel: .opex),
        ],
        "reverse-lunge": [
            ExerciseVideo(id: "Q2k3kYbtOcI", title: "Dumbbell Reverse Lunge", channel: .opex),
            ExerciseVideo(id: "xrPteyQLGAo", title: "How To Reverse Lunge", channel: .pureGym),
        ],
        "reverse-pec-deck": [
            ExerciseVideo(id: "SEuJniEmTIw", title: "Reverse Machine Fly: Demonstration", channel: .strengthLog),
        ],
        "reverse-wrist-curl": [
            ExerciseVideo(id: "UcwgCTkVvIQ", title: "How To Do Wrist Extensions", channel: .pureGym),
        ],
        "romanian-deadlift": [
            ExerciseVideo(id: "bT5OOBgY4bc", title: "Romanian Deadlift - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "cIQaaphJZeY", title: "Romanian Deadlift: Demonstration", channel: .strengthLog),
        ],
        "rope-pushdown": [
            ExerciseVideo(id: "y6EdXBdL75A", title: "Rope Cable Tricep Pushdown", channel: .opex),
            ExerciseVideo(id: "FgXQdSOhpL0", title: "Triceps Pushdown With Rope: Demonstration", channel: .strengthLog),
        ],
        "rope-straight-arm-pulldown": [
            ExerciseVideo(id: "iyJ15x6yMEw", title: "Straight Arm Cable Rope Pulldown", channel: .opex),
        ],
        "rowing-machine": [
            ExerciseVideo(id: "AiRsxDVbymw", title: "Row - OPEX Exercise Library", channel: .opex),
        ],
        "russian-twist": [
            ExerciseVideo(id: "Hvtxbidjins", title: "Russian Twist", channel: .opex),
            ExerciseVideo(id: "99T1EfpMwPA", title: "How To Do A Russian Twist", channel: .pureGym),
        ],
        "scapular-pull-up": [
            ExerciseVideo(id: "tBg1uk2K964", title: "Scapular Pull-Up", channel: .opex),
        ],
        "seal-row": [
            ExerciseVideo(id: "YjfeCqVSs5Y", title: "Seal Row: Demonstration", channel: .strengthLog),
        ],
        "seated-cable-row": [
            ExerciseVideo(id: "4ZbqM_gcgAI", title: "Seated Cable Row", channel: .opex),
            ExerciseVideo(id: "SJZKt8Wz3oo", title: "Cable Close Grip Seated Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "lJoozxC0Rns", title: "How To Do A Seated Cable Row", channel: .pureGym),
        ],
        "seated-calf-raise": [
            ExerciseVideo(id: "2Q-HQ3mnePg", title: "Seated Calf Raise Machine", channel: .opex),
            ExerciseVideo(id: "gUbAxGQ0Z5s", title: "Seated Calf Raise: Demonstration", channel: .strengthLog),
        ],
        "seated-front-raise": [
            ExerciseVideo(id: "8gUnEDhVR9I", title: "Seated Dumbbell Front Raise", channel: .opex),
        ],
        "seated-leg-curl": [
            ExerciseVideo(id: "ceG0f6ntNcw", title: "Seated Hamstring Curl Machine", channel: .opex),
            ExerciseVideo(id: "6FDNHa-OlVQ", title: "Leg Curl Seated: Demonstration", channel: .strengthLog),
        ],
        "seated-overhead-press": [
            ExerciseVideo(id: "3GdU0M_5k9g", title: "Seated Press - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "U-LRZmC_oD8", title: "Seated Barbell Overhead Press: Demonstration", channel: .strengthLog),
        ],
        "seated-rear-delt-fly": [
            ExerciseVideo(id: "MMgl5ZtN278", title: "Seated Rear Delt Raise - OPEX Exercise Library", channel: .opex),
        ],
        "seated-spinal-twist": [
            ExerciseVideo(id: "NjKug0P2eFg", title: "Seated Spinal Twist", channel: .opex),
        ],
        "side-lying-leg-raise": [
            ExerciseVideo(id: "zrZuHi7EeWs", title: "Side Lying Leg Raises - OPEX Exercise Library", channel: .opex),
        ],
        "side-plank": [
            ExerciseVideo(id: "Oe9Tp9SvTCE", title: "How To Do A Side Plank", channel: .pureGym),
        ],
        "single-arm-cable-chest-press": [
            ExerciseVideo(id: "WWX0jJzjuiY", title: "Single Arm Cable Chest Press - OPEX Exercise Library", channel: .opex),
        ],
        "single-arm-cable-curl": [
            ExerciseVideo(id: "0Fofg1WBvFY", title: "Single Arm Cable Curl", channel: .opex),
        ],
        "single-arm-cable-front-raise": [
            ExerciseVideo(id: "acozHQv1JLk", title: "Cable Single Arm Front Raise", channel: .opex),
        ],
        "single-arm-cable-overhead-extension": [
            ExerciseVideo(id: "Bomdsos37GU", title: "Single Arm Overhead Tricep Cable Extension - OPEX Exercise Library", channel: .opex),
        ],
        "single-arm-cable-row": [
            ExerciseVideo(id: "SkMJJKd8Bec", title: "Single Arm Seated Cable Row", channel: .opex),
            ExerciseVideo(id: "WUVlks7G2GM", title: "Cable Row Seated Single Arm: Demonstration", channel: .strengthLog),
        ],
        "single-arm-incline-db-press": [
            ExerciseVideo(id: "SnZ75pFB7Wo", title: "Single Arm Incline Dumbbell Bench Press", channel: .opex),
        ],
        "single-arm-lat-pulldown": [
            ExerciseVideo(id: "HBC5s98wXko", title: "Single Arm Cable Lat Pulldown Machine", channel: .opex),
            ExerciseVideo(id: "wTs9lEmykN8", title: "One-Handed Lat Pulldown: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "LPahgWM7eUU", title: "How To Do Single Lat Pulldowns", channel: .pureGym),
        ],
        "single-arm-machine-row": [
            ExerciseVideo(id: "UR9pPVhuW6g", title: "Single Arm Chest Supported Row Machine", channel: .opex),
        ],
        "single-leg-calf-raise": [
            ExerciseVideo(id: "9OKjv_iDa-g", title: "Single Leg Standing Calf Raise - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "IphGZ8OlfYg", title: "How To Do A Single Leg Calf Raise", channel: .pureGym),
        ],
        "single-leg-extension": [
            ExerciseVideo(id: "U0tcA7b4c3k", title: "Single Leg Leg Extension Machine", channel: .opex),
            ExerciseVideo(id: "82IuSLk5zNc", title: "How To Do A Single Leg Extension", channel: .pureGym),
        ],
        "single-leg-hip-thrust": [
            ExerciseVideo(id: "1u-b25VJVFU", title: "How To Do Single Leg Hip Thrusts", channel: .pureGym),
        ],
        "single-leg-lying-leg-curl": [
            ExerciseVideo(id: "2x5VUTGDGlo", title: "Single Leg Prone Hamstring Curl Machine", channel: .opex),
        ],
        "single-leg-press": [
            ExerciseVideo(id: "gspQiEILqOw", title: "Leg Press Machine Single Leg Press", channel: .opex),
            ExerciseVideo(id: "sxF9BcDt-yY", title: "How To Do A Single Leg Press", channel: .pureGym),
        ],
        "single-leg-rdl": [
            ExerciseVideo(id: "pJewPISyHjw", title: "Dumbbell Single Leg Romanian Deadlift - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "hk80eAoQshc", title: "How To Do A Single Leg Deadlift", channel: .pureGym),
        ],
        "single-leg-seated-leg-curl": [
            ExerciseVideo(id: "h5NievMGthk", title: "Single Leg Seated Hamstring Curl Machine", channel: .opex),
        ],
        "sissy-squat": [
            ExerciseVideo(id: "_kuzM5gKU8U", title: "Sissy Squat", channel: .opex),
        ],
        "sit-up": [
            ExerciseVideo(id: "f9Yi_74xF_c", title: "Sit Up - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "qWfrNh6-jIE", title: "Sit-Up: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "T3XsCC2Td1g", title: "How To Do Sit Ups", channel: .pureGym),
        ],
        "ski-erg": [
            ExerciseVideo(id: "W94kmOmBGCE", title: "Ski Erg", channel: .opex),
        ],
        "skull-crusher": [
            ExerciseVideo(id: "Vy8uBsLYTYs", title: "Barbell Lying Triceps Extension: Demonstration", channel: .strengthLog),
        ],
        "sled-pull": [
            ExerciseVideo(id: "EOa0-MNaw6k", title: "Reverse Sled Drag", channel: .opex),
        ],
        "sled-push": [
            ExerciseVideo(id: "rB4LFuZM_i8", title: "Sled Push", channel: .opex),
            ExerciseVideo(id: "QwscR2BhdEg", title: "How To Do The Sled Push", channel: .pureGym),
        ],
        "smith-behind-neck-press": [
            ExerciseVideo(id: "Ex81dYhX8FI", title: "Smith Machine Behind the Neck Press", channel: .opex),
        ],
        "smith-bench-press": [
            ExerciseVideo(id: "1UMDU-HmGYc", title: "Smith Machine Bench Press", channel: .opex),
            ExerciseVideo(id: "2TBOciYPzkk", title: "Smith Machine Bench Press: Demonstration", channel: .strengthLog),
        ],
        "smith-calf-raise": [
            ExerciseVideo(id: "ofEDDXpFgj8", title: "Smith Machine Calf Raise", channel: .opex),
        ],
        "smith-close-grip-press": [
            ExerciseVideo(id: "G8FlztZvfJ8", title: "Smith Machine Close Grip Bench Press", channel: .opex),
        ],
        "smith-hip-thrust": [
            ExerciseVideo(id: "BakGsAociA4", title: "Smith Machine Hip Thrust", channel: .opex),
        ],
        "smith-incline-press": [
            ExerciseVideo(id: "XLP7spQFAdM", title: "Smith Machine Incline Bench Press", channel: .opex),
            ExerciseVideo(id: "4gz7KkoauYI", title: "Smith Machine Incline Bench Press: Demonstration", channel: .strengthLog),
        ],
        "smith-lunge": [
            ExerciseVideo(id: "j-TJxRRPu64", title: "Smith Machine Split Squat", channel: .opex),
        ],
        "smith-rdl": [
            ExerciseVideo(id: "G6saqfkdBFQ", title: "Smith Machine Romanian Deadlift", channel: .opex),
        ],
        "smith-row": [
            ExerciseVideo(id: "r0VYu9hwfNY", title: "Smith Machine Bent Over Row", channel: .opex),
        ],
        "smith-shoulder-press": [
            ExerciseVideo(id: "oYbWXyEdQkQ", title: "Smith Machine Seated Overhead Press", channel: .opex),
            ExerciseVideo(id: "EE_8YWs4sm4", title: "Smith Machine Shoulder Press: Demonstration", channel: .strengthLog),
        ],
        "smith-squat": [
            ExerciseVideo(id: "QcmonZUuumg", title: "Smith Machine Back Squat", channel: .opex),
            ExerciseVideo(id: "aT-1WbC4YaI", title: "Smith Machine Squat: Demonstration", channel: .strengthLog),
        ],
        "smith-upright-row": [
            ExerciseVideo(id: "m2cnRkkYwc0", title: "Smith Machine Upright Row", channel: .opex),
        ],
        "snatch-grip-deadlift": [
            ExerciseVideo(id: "vVacVXlpLuA", title: "Snatch Grip Deadlift: Demonstration", channel: .strengthLog),
        ],
        "spider-curl": [
            ExerciseVideo(id: "9Dd8iiEUs_Q", title: "How To Do Spider Curls", channel: .pureGym),
        ],
        "split-squat": [
            ExerciseVideo(id: "Wcmg-3iHwjQ", title: "Dumbbell Split Squat", channel: .opex),
        ],
        "squat": [
            ExerciseVideo(id: "j-KDHkRMer0", title: "Back Squat - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "zSVS97OYbaw", title: "Barbell Squat: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "rrJIyZGlK8c", title: "How To Do A Barbell Back Squat", channel: .pureGym),
        ],
        "squeeze-press": [
            ExerciseVideo(id: "lNPH4gf4g08", title: "Dumbbell Crush Press - OPEX Exercise Library", channel: .opex),
        ],
        "stair-climber": [
            ExerciseVideo(id: "HxbLUtI2wF8", title: "Stair Master", channel: .opex),
        ],
        "standing-db-shoulder-press": [
            ExerciseVideo(id: "OM23fjJB3-0", title: "Standing Dumbbell Press - OPEX Exercise Library", channel: .opex),
        ],
        "standing-quad-stretch": [
            ExerciseVideo(id: "kzAsm4WQqvQ", title: "How To Do A Standing Quad Stretch", channel: .pureGym),
        ],
        "step-up": [
            ExerciseVideo(id: "Zp7RG4jFScw", title: "Dumbbell Step Up - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "DxUNi119Qzs", title: "How To Do A Dumbbell Step Up", channel: .pureGym),
        ],
        "stiff-leg-deadlift": [
            ExerciseVideo(id: "5xC8GmUmSog", title: "Stiff-Legged Deadlift: Demonstration", channel: .strengthLog),
        ],
        "straight-arm-pulldown": [
            ExerciseVideo(id: "nAkTIeJ_Aus", title: "Standing Cable Straight Arm Pulldown", channel: .opex),
            ExerciseVideo(id: "ey9Fv3FGrRg", title: "How To Do Straight Arm Lat Pulldowns", channel: .pureGym),
        ],
        "suitcase-carry": [
            ExerciseVideo(id: "28BIZccT5fs", title: "Single Arm Farmers Carry - OPEX Exercise Library", channel: .opex),
        ],
        "sumo-deadlift": [
            ExerciseVideo(id: "OKMDYjnK8m8", title: "Sumo Deadlift - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "TcvBaozg8xg", title: "Sumo Deadlift: Demonstration", channel: .strengthLog),
        ],
        "sumo-squat": [
            ExerciseVideo(id: "vBA3vyOxJv0", title: "Dumbbell Sumo Squat", channel: .opex),
        ],
        "superman": [
            ExerciseVideo(id: "v4nNlF3WDs0", title: "Superman", channel: .opex),
            ExerciseVideo(id: "kTMBsUwEGPM", title: "How To Do Superman Exercises", channel: .pureGym),
        ],
        "t-bar-row": [
            ExerciseVideo(id: "UKGN2LVe0Tg", title: "Landmine Row with Handle - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "hN7aHPE9auo", title: "T-Bar Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "hYo72r8Ivso", title: "How To Do T Bar Rows (Landmine Rows)", channel: .pureGym),
        ],
        "thread-the-needle": [
            ExerciseVideo(id: "lmZbVBN-iRY", title: "Thread the Needle", channel: .opex),
        ],
        "toes-to-bar": [
            ExerciseVideo(id: "UdJYY1Ilk_o", title: "Strict Toes to Bar", channel: .opex),
            ExerciseVideo(id: "UmWDstJQz9Y", title: "How To Do Toes To Bar Exercise", channel: .pureGym),
        ],
        "trap-bar-deadlift": [
            ExerciseVideo(id: "FYx76NSijfU", title: "Trap Bar Deadlift", channel: .opex),
            ExerciseVideo(id: "gIURejjI_j8", title: "Trap Bar Deadlift With High Handles: Demonstration", channel: .strengthLog),
        ],
        "treadmill": [
            ExerciseVideo(id: "8Tk_tvIbjBM", title: "Treadmill", channel: .opex),
        ],
        "triceps-kickback": [
            ExerciseVideo(id: "JPmbMOu4IYw", title: "How To Do A Tricep Kickback", channel: .pureGym),
        ],
        "triceps-pushdown": [
            ExerciseVideo(id: "FiaoxKgRgNA", title: "Straight Bar Tricep Pushdown", channel: .opex),
            ExerciseVideo(id: "t99Ea1wQCKM", title: "Tricep Pushdown With Bar: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "LXkCrxn3caQ", title: "How To Do A Tricep Pushdown", channel: .pureGym),
        ],
        "trx-row": [
            ExerciseVideo(id: "yCuSGoe1gjY", title: "How To Do TRX Rows", channel: .pureGym),
        ],
        "upright-row": [
            ExerciseVideo(id: "7di6TT4wAFk", title: "Barbell Upright Row: Demonstration", channel: .strengthLog),
            ExerciseVideo(id: "8UvsRWUb0YU", title: "How To Do Upright Rows", channel: .pureGym),
        ],
        "v-up": [
            ExerciseVideo(id: "4X3xVPrSNNg", title: "V-Up - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "cSCyyfBti7U", title: "How To Do A V Sit Up", channel: .pureGym),
        ],
        "walking-lunge": [
            ExerciseVideo(id: "u_PXDFijuSo", title: "Dumbbell Walking Lunge  - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "mAgbXQdd4LM", title: "How To Do Walking Lunges", channel: .pureGym),
        ],
        "wall-ball": [
            ExerciseVideo(id: "ZRO2yxaibc0", title: "Wall Ball", channel: .opex),
        ],
        "wall-sit": [
            ExerciseVideo(id: "CoGaiX4P_BQ", title: "Wall Sit - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "6Li55TURhVg", title: "How To Do A Wall Sit", channel: .pureGym),
        ],
        "weighted-plank": [
            ExerciseVideo(id: "-ptxB7anlPI", title: "Weighted Forearm Plank", channel: .opex),
            ExerciseVideo(id: "aET_xBkImX8", title: "How To Do A Plate Weighted Plank", channel: .pureGym),
        ],
        "weighted-push-up": [
            ExerciseVideo(id: "eM89z8sojy4", title: "Weighted Push Up", channel: .opex),
        ],
        "wide-grip-bench-press": [
            ExerciseVideo(id: "Lb-BXthcK7s", title: "Wide Grip Bench Press - OPEX Exercise Library", channel: .opex),
        ],
        "wide-grip-cable-row": [
            ExerciseVideo(id: "vFRseGnFv5M", title: "Cable Wide Grip Seated Row: Demonstration", channel: .strengthLog),
        ],
        "wide-grip-pull-up": [
            ExerciseVideo(id: "7IV729pBFUc", title: "Wide Grip Pull-Up", channel: .opex),
        ],
        "wide-grip-upright-row": [
            ExerciseVideo(id: "Xpu0C50pD-U", title: "How To Do A Barbell Wide Grip Upright Row", channel: .pureGym),
        ],
        "wide-push-up": [
            ExerciseVideo(id: "UFa702F5WnY", title: "How To Do Wide Grip Push up", channel: .pureGym),
        ],
        "wrist-curl": [
            ExerciseVideo(id: "3VLTzIrnb5g", title: "How To Do Wrist Curls", channel: .pureGym),
        ],
        "y-raise": [
            ExerciseVideo(id: "ax9Gg8djfig", title: "Prone Trap 3 Raise - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "gDHQX1iend4", title: "How To Do Y Raises (Incline)", channel: .pureGym),
        ],
        "z-press": [
            ExerciseVideo(id: "cp__wvXJcDQ", title: "Z Press - OPEX Exercise Library", channel: .opex),
        ],
        "zottman-curl": [
            ExerciseVideo(id: "ZXbOOIOPOi8", title: "Dumbbell Zottman Curl - OPEX Exercise Library", channel: .opex),
            ExerciseVideo(id: "27l5XYDMNYQ", title: "How To Do A Zottman Curl", channel: .pureGym),
        ],
    ]
}
