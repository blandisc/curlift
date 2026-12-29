# El motor de entrenamiento, medido

Cómo sugiere Curlift pesos, descansos y avisos de estancamiento; qué tan bien lo hace, con un número, y cómo se mide.
Banco: `ios/Packages/CenitCore/Tests/BancoMotorTests`. Medido el 22 dic 2026.

## Los números

Personas de calificar: ninguna se usó para ajustar el motor. Base = el motor anterior.

| Qué | Antes | Meta | Hoy | ¿Llegó? |
|---|---|---|---|---|
| Peso en el blanco, lineal | 18.0 % | 30 % | 34.6 % | Sí |
| Peso en el blanco, doble | 28.1 % | 33 % | 39.2 % | Sí |
| Peso en el blanco, por reserva | 26.0 % | 33 % | 33.9 % | Sí |
| Series que no llegan a sus reps, lineal | 51.9 % | 25 % | 15.4 % | Sí |
| Series que no llegan, doble | 28.6 % | 20 % | 13.9 % | Sí |
| Series que no llegan, por reserva | 18.3 % | 18 % | 11.9 % | Sí |
| Sesiones demasiado pesadas (lineal / doble / reserva) | 67.2 / 45.3 / 29.4 % | que baje | 27.8 / 27.9 / 22.4 % | Sí |
| Sesiones demasiado ligeras (lineal / doble / reserva) | 14.8 / 26.6 / 44.6 % | que no suba | 37.7 / 33.0 / 43.7 % | Solo por reserva |
| Falsas alarmas de estancado (lineal / doble / reserva) | 28.0 / 18.7 / 57.2 % | menos de 10 % | 3.8 / 2.4 / 4.4 % | Sí |
| Descanso por tiempo: alcanza | 77.4 % | 85 % | 81.5 % | No |
| Descanso por pulso: alcanza | 80.6 % | 80 % o más | 79.3 % | No, por poco |
| Descanso por pulso: minutos de sobra | 1.75 | 1.3 o menos | 1.47 | No |
| Fuerza ganada en 12 semanas (lineal / doble / reserva) | 5.9 / 5.7 / 5.3 % | que no baje | 5.6 / 5.7 / 5.4 % | Casi igual |

- **En el blanco**: las tres series quedan, en promedio, a una rep o menos de dejar 2 en reserva. Más de una rep por debajo
  es demasiado pesado; más de una por encima, demasiado ligero.
- **Por qué esas metas**: un entrenador imposible, que sabe tu fuerza exacta pero no cómo amaneciste, atina 43.6 % y ve
  fallar 14.5 % de las series. El 100 % no existe: tu fuerza cambia alrededor de 3 % de un día a otro. Las metas cubren cerca
  de la mitad de la distancia a ese techo en la lineal, y entre un tercio y dos quintos en las otras dos.
- **Alcanza** (descanso): la serie siguiente pierde como mucho una rep. **De sobra**: minutos después de ese punto.
- **Lo que costó**: hay más sesiones ligeras en lineal y doble, y el estancamiento verdadero se avisa más tarde (4.5 a 5 semanas
  en vez de 0.5 a 2) y se encuentra menos: 80 / 75 / 79 % dentro de las 16 sesiones que dura la prueba (antes 100 / 95 / 100 %,
  porque avisaba casi siempre). La fuerza ganada queda casi igual: la mejora es fallar mucho menos, no crecer más rápido.

### Comprobado con un grupo nuevo

Las personas de calificar ya se miraron varias veces. Por eso la versión final se corrió una sola vez con otro grupo (semilla
55000007, nunca usada; 3,000 casos por regla: 6 perfiles × 5 ejercicios × 100 personas). Las tres versiones enfrentan los mismos
sorteos: la anterior, la primera mejora y la de hoy.

| Regla | Series que no llegan | En el blanco | Frente a la original: fallan menos / igual / más | Fuerza a 12 semanas |
|---|---|---|---|---|
| Lineal | 52.3 → 17.1 → 14.7 % | 18.7 → 32.5 → 36.2 % | 99.4 / 0.5 / 0.1 % | 5.68 → 5.29 → 5.39 % |
| Doble | 27.1 → 13.7 → 13.5 % | 29.6 → 34.8 → 41.2 % | 76.7 / 5.8 / 17.5 % | 5.50 → 5.42 → 5.53 % |
| Por reserva | 16.8 → 10.8 → 11.2 % | 27.7 → 32.5 → 35.9 % | 68.1 / 9.4 / 22.5 % | 5.19 → 5.30 → 5.26 % |

Intervalos del 95 % del cambio frente a la original, en puntos: falladas −38.2 a −37.0, −14.3 a −12.9 y −6.1 a −5.2; blanco
+17.1 a +18.0, +11.2 a +12.2 y +7.7 a +8.8. Solo cubren el azar de la simulación, no los errores del modelo. Falsas alarmas
en este grupo: 2.9 / 1.3 / 3.6 %.

Donde no mejora: por reserva, quien no anota su esfuerzo ahora falla más (10.5 → 15.8 %), porque antes nunca subía de peso; su
blanco se duplica (16.2 → 33.1 %). Y por reserva la versión de hoy falla un poco más que la primera mejora (+0.4 puntos).

### Encendido

La app pasa `plannedReps` y `now` a `ProgressionContext`, y durante el descanso propone otro peso
(`SessionNextWeight.swift`). La tabla de arriba mide el motor sin ellas; esta, lo que agregan.

| Qué | Sin | Con |
|---|---|---|
| Sumar reps cuando el siguiente peso es un salto grande: en el blanco, lineal | 34.6 % | 36.4 % |
| Primera sesión tras más de 3 semanas, series que no llegan (lineal / doble / reserva) | 79 / 80 / 78 % | 16 / 5 / 21 % |
| Ajustar el peso durante la sesión: sesiones que de verdad salen en el blanco (lineal / doble / reserva) | 37.7 / 40.7 / 34.9 % | 45.1 / 48.4 / 45.9 % |
| Lo mismo: series que no llegan | 15.1 / 13.2 / 11.4 % | 11.2 / 10.7 / 7.4 % |

Ajustar durante la sesión se mide con las otras dos encendidas en ambas columnas. Baja 5 % o un paso si la serie salió 1.5 puntos más
dura de lo buscado, y sube un paso si sobraron 2 o más. Cambia el peso en la mitad de las sesiones de quien anota su esfuerzo, una
de cada tres series, y supone que la persona siempre acepta.

Al volver con la doble, 66 % de esas primeras sesiones quedan ligeras. La cifra depende del supuesto de cuánta fuerza se
pierde, que es de lo menos seguro del modelo.

## Qué prueba esto y qué no

Prueba que las reglas se comportan bien con personas inventadas cuya fuerza, fatiga y ruido salen de estudios publicados y no
de las fórmulas del motor. **No prueba que una persona real gane más fuerza ni que se sienta mejor.** Solo sesiones reales
dicen si el peso se sintió bien, si la gente hace caso y si anota su esfuerzo.

Límites conocidos:
- La fatiga cansa un poco de más: en 4 ejercicios de Senna que no se usaron para ajustarla, el error medio es 0.77 reps, con
  sesgo de −0.65.
- La cifra depende del ruido diario. Con 1.5 % la lineal sube a 45.1 y la doble a 52.1; con 4.2 % bajan a 29.0 y 31.8
  (techos: 57.8 y 35.3).
- Cuánto se pierde en una pausa y cuánto se gana por semana son supuestos con apoyo, no medidas de usuarios de Curlift.
- Quien pone el pulso en el banco se recupera según una curva simple; el pulso real de la muñeca tiene fallas que aquí no
  aparecen.

## Qué estaba mal y qué cambió

1. **Miraba solo la última sesión.** Ahora lleva una sola cuenta de tu fuerza con todas (`Readiness.strength`): cada sesión la mueve
   35 % hacia lo que mostró. Con ella pregunta cuántas reps te sobrarían con cada peso y elige el que deja lo que se busca.
   Reemplazó cuatro reglas sueltas. Solo cambia de peso si la diferencia vale la pena.
2. **Subía por completar, aunque fuera al límite.** El ACSM (2009) sugiere subir 2–10 % cuando salen 1 o 2 reps de más. Con esfuerzo
   anotado, ahora repite si el siguiente saldría muy justo. Sin esfuerzo anotado, completar sube.
3. **Rebotaba.** Baja un paso si faltó una rep o más por serie, y quien no anota esfuerzo confirma dos veces antes de reintentar.
4. **La doble nunca bajaba y sumaba de una en una.** Ahora baja un paso cuando falta mucho y propone las reps que ya puedes.
5. **La reserva perseguía el ruido** con una sola sesión y sin contar la barra. Nunca va en contra de lo que anotaste la última vez.
6. **Avisaba estancamiento a quien progresaba.** Ahora pide además 3 semanas, que lo mismo cueste menos cuenta como avance, y si la
   última vez sobraron 3 reps o más no avisa: el peso es ligero.
7. **El descanso por pulso esperaba de más.** El máximo baja de 3:00/4:00/5:00 a 3:00/3:30/4:00. El mínimo de 2:00 sigue.

**Probado y descartado** (con las personas de ajustar): seguir también la tendencia de mejora (no aporta); bajar de peso por una sola
rep que faltó (medio punto, y se siente injusto); restar toda la reserva que la gente anota de menos (atina un punto más y falla tres
más); reiniciar la cuenta de estancamiento por un solo día fácil (esconde la mitad de los de verdad).

**Frente a otras apps**: Fitbod, RP y Alpha Progression calculan más cosas, pero no enseñan un número
de acierto comparable en la app. Un preprint de Fitbod (Marzagão 2026) estudia sus propios registros. No hay cómo decir con
honestidad que Curlift atina más o menos que ellas.

**Descanso de las series largas**: el automático de 10 reps o más es 3:00, o 3:30 si fue pesada; cuentan las reps que
tocaban o las que salieron, las que sean más. Con 12 reps alcanza 58 % de las veces (antes 46 %) y en total
81.5 % (antes 77.4 %). Por pulso no cambia.

**Dejar un ejercicio a medias** ya no cuenta como completo ni como fallo: se repite el peso. Cuántas series tocaban sale
de la foto de la sesión; se mira en las últimas 6 de cada ejercicio. Las sesiones sin foto cuentan como completas. El
banco no lo mide: sus personas siempre terminan.

**Encontrado y no cambiado**: las series de 5 reps descansan de sobra (2.7 min).

**En el reloj**: también se propone otro peso durante el descanso, con un botón, con el iPhone conectado.

## Cómo correrlo

Desde `ios/Packages/CenitCore`. No usa simulador.

```bash
swift test --filter Metas
```

```bash
BANCO_MOTOR=1 swift test -c release --filter Reporte
```

`MetasTests` corre siempre y falla si el motor retrocede. El reporte acepta `BANCO_PERSONAS` (120), `BANCO_AJUSTE=1` (personas
de ajustar), `BANCO_SEMILLA` (otras personas),
`BANCO_DIA` (ruido diario, 0.03) y `BANCO_DETALLE=1`. Se ajusta solo con `BANCO_AJUSTE=1`; si se ajusta mirando
las personas de calificar, el número deja de valer.

## Cómo medirlo con el historial real, en el iPhone

Propuesta, sin construir. Nada sale del teléfono: es una función pura sobre lo ya guardado, sin modelo nuevo de datos.

1. Para cada ejercicio y cada sesión pasada, pedirle al motor su propuesta usando solo las sesiones anteriores.
2. Comparar con lo que pasó, solo donde la persona usó ese peso (a un paso o menos de distancia).
3. Tres números: **reps que salieron** (series completas), **en el blanco** (con esfuerzo anotado, a una rep o menos de la meta)
   y **le hiciste caso** (sesiones donde no cambiaste el peso).
4. Correrlo con el motor de antes y el nuevo sobre las mismas sesiones, y no concluir nada con menos de 30 sesiones por regla.

Aviso: donde la persona usó otro peso no se sabe qué habría pasado con el propuesto, así que esas sesiones se cuentan aparte.

## Fuentes

Leídas o verificadas en su página o resumen:
- Reps según el peso: Nuzzo et al. 2024, *Sports Med* 54:303–321.
- Reps que se pierden según el descanso: Yoon y Kim 2023, *Appl Sci* 13(13):7850 (8 personas; ajustar). Miranda et al. 2009,
  *JSSM* 8:388–392 y Senna et al. 2009, *JSSM* 8:197–202 (comprobar).
- Error al estimar la reserva: Halperin et al. 2022, *Sports Med* 52:377–390; Refalo et al. 2024, *JSCR* 38:e78–e85 (citado en
  Marzagão).
- Variación de un día a otro: Grgic et al. 2020 (variación mediana de 4.2 % entre pruebas); Craven et al. 2022 (dormir mal).
- Ritmo de progreso: Steele et al. 2022, *RQES* (14,690 personas); Latella et al. 2020.
- Pausas: McMaster et al. 2013, *Sports Med* 43(5):367–384 (solo resumen; atletas de élite); Bosquet et al. 2013.
- Cuándo subir: ACSM 2009; Plotkin et al. 2022 (subir reps o peso, ambos sirven).
- Ajustar según el esfuerzo: Hickmott et al. 2022 y Zhang et al. 2021, que no concluyen lo mismo. Cerca del fallo: Refalo
  et al. 2023; Robinson et al. 2024.
- Descanso por pulso: Buskard et al. 2017, *JEPonline* 20(1):13–22 (34 personas). Semana ligera: Coleman et al. 2024, *PeerJ*
  12:e16777.
- Marzagão 2026, arXiv 2603.17495 (Fitbod; preprint, sin revisión por pares).
