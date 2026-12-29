# Datos reales para medir el motor (CenitMotion)

Grabaciones de otros para medir el conteo con movimiento real. Los datos **no van al repo**; se bajan a una carpeta
temporal y se pasan a las pruebas por variable de entorno (`RealDatasetTests.swift`).

| Conjunto | Licencia | Qué es |
| --- | --- | --- |
| Gym Workout IMU (Kaggle) | MIT | Apple Watch SE, muñeca izquierda, 100 Hz, 164 series (una por CSV, reps en `reps`) |
| RecoFit (Microsoft) | CDLA-Permissive-2.0 | Brazalete en el antebrazo, 50 Hz, 200+ personas; series sueltas y sesiones completas |

```sh
D=/tmp/cenit-datos; mkdir -p $D && cd $D
# Kaggle (público, sin cuenta)
curl -sL -o gym.zip https://www.kaggle.com/api/v1/datasets/download/shakthisairam123/gym-workout-imu-dataset && unzip -q gym.zip
# RecoFit (1.5 GB cada uno)
curl -sL -o single.mat https://media.githubusercontent.com/media/microsoft/Exercise-Recognition-from-Wearable-Sensors/main/exercise_data.50.0000_singleonly.mat
curl -sL -o multi.mat https://media.githubusercontent.com/media/microsoft/Exercise-Recognition-from-Wearable-Sensors/main/exercise_data.50.0000_multionly.mat
python3 -m venv venv && venv/bin/pip install numpy scipy
venv/bin/python -I <repo>/ios/Tools/DatosReales/recofit_series.py single.mat recofit-series      # al formato de Kaggle
venv/bin/python -I <repo>/ios/Tools/DatosReales/recofit_sesiones.py multi.mat recofit-sesiones 60 # 60 sesiones

cd <repo>/ios/Packages/CenitMotion
CENIT_REAL_DIR=$D/Whales1and2_Raw_Labelled swift test --filter RealDataset
CENIT_REAL_DIR=$D/recofit-series swift test --filter RealDataset
CENIT_SESSIONS_DIR=$D/recofit-sesiones swift test --filter RealSession
```

`CENIT_SLOWFRAC`, `CENIT_SLOWCUT` y `CENIT_MINCONF` cambian el perfil de reglas; `CENIT_DETECTOR=modelo` usa el
modelo, y `CENIT_ENDHOLD` y `CENIT_ENDTHRESHOLD` lo ajustan. En `-c release -Xswiftc -enable-testing` corre unas 10 veces
más rápido.

## Entrenar el modelo de series

```sh
venv/bin/pip install scikit-learn
cd <repo>/ios/Packages/CenitMotion
CENIT_SESSIONS_DIR=$D/recofit-sesiones CENIT_EXPORT_FEATURES=$D/medidas.csv \
  swift test -c release -Xswiftc -enable-testing --filter "RealSessionTests/exportFeatures"
$D/venv/bin/python -I <repo>/ios/Tools/DatosReales/entrenar.py $D/medidas.csv Sources/CenitMotion/Resources/set-model.json
CENIT_DETECTOR=modelo CENIT_SESSIONS_DIR=$D/recofit-sesiones swift test -c release -Xswiftc -enable-testing \
  --filter "RealSessionTests/recofitSessions"
```

Las medidas (`SetFeatures`) las calcula Swift, el mismo código del reloj. Una de cada cinco personas queda fuera del
entrenamiento y es con la que se mide.

Medido el 6 nov 2026 con 19 personas que el modelo no vio (28 sesiones, 17 h):

| | Reglas | Modelo |
| --- | --- | --- |
| Encuentra la serie | 46 % | 98 % |
| Precisión | 78 % | 90 % |
| Error del fin (mediana) | 17 s | 1.3 s |
| Aviso tras soltar la pesa | 19 s | 7 s (con `endHold` 5) |
| Reps ±1 | 57 % | 60 % |

Con Apple Watch (Kaggle): encuentra 94 % de las series (las reglas, 31 %); reps ±1, 34 %. Contar reps es lo que falta:
se probó contar por ritmo (mejor con Apple Watch, peor con RecoFit) y no se dejó.

Medido el 6 nov 2026 (perfil de muñeca móvil): en 60 sesiones completas encuentra 43 % de las series, inventa 2.4 por
hora, avisa a los 21 s (mediana) y acierta ±1 rep en 60 %.
