import SwiftUI

/// La escala del Apple Watch.
///
/// Es la jerarquía de la Live Activity v6 B en la muñeca: arriba qué toca, al centro un número grande, abajo una sola
/// acción. **Excepciones del sistema**: el número de 52 (el mayor que cabe en el reloj, fuera de la escala de iOS) y los
/// radios del marco del reloj. Fondo negro siempre: el reloj no tiene modo claro.
///
/// Los tamaños de letra son los del diseño con Dynamic Type de watchOS (`@ScaledMetric` relativo a su estilo), hasta
/// `maxDynamicType(for)`: más allá no cabe la pantalla.
public enum WatchMetrics {
    // MARK: Pantallas

    /// Series 11 de 46 mm (el diseño).
    public static let screen46 = CGSize(width: 208, height: 248)
    /// El reloj chico de antes: 184 × 224 es la pantalla del de 44 mm (SE y Series 4 a 6, 368 × 448 px); el nombre se
    /// quedó de cuando se creía el de 42.
    public static let screen42 = CGSize(width: 184, height: 224)
    /// El de 42 mm de la Series 10 y 11 (el simulador lo dibuja a 374 × 446 px): un poco más ancho y uno más bajo. La prueba
    /// del riel lo mide también (en él «Empezar» se cortaba abajo y no se veía en las pruebas).
    public static let screen42Series10 = CGSize(width: 187, height: 223)
    /// El Ultra de 49 mm (el 1 y el 2).
    public static let screenUltra = CGSize(width: 205, height: 251)
    /// El Ultra 3 y el 4 (49 mm), un poco más grandes.
    public static let screenUltra4 = CGSize(width: 211, height: 257)
    /// El radio de la pantalla del reloj (lo pone el sistema; aquí para la galería y los snapshots). Excepción del sistema.
    public static let screenRadius: CGFloat = 48
    /// El Ultra (49 mm, 205 × 251; el Ultra 3, 211 × 257) redondea más: medido con la máscara del simulador (`simctl io
    /// screenshot --mask=alpha`), su curva empieza a 64 pt del borde y la del de 42 y 46 a 47. Con 48 el aro se salía de la
    /// pantalla en las esquinas del Ultra («se come en las esquinas»).
    public static let screenRadiusUltra: CGFloat = 62
    /// El Ultra 3 y el 4 (211 × 257) redondean un poco más: su curva empieza a 67 pt del borde (máscara del simulador del
    /// Ultra 4). Con el radio del Ultra 2, el aro se acercaba a la orilla en las esquinas.
    public static let screenRadiusUltra4: CGFloat = 64.5
    /// El Ultra se reconoce por la altura: es el único de más de 250 pt (el de 46 mm mide 248).
    public static func isUltra(_ size: CGSize) -> Bool { size.height > 250 }
    /// El radio de la pantalla de ese tamaño (el tamaño real: la app del reloj lo lee de `WKInterfaceDevice`).
    public static func screenRadius(for size: CGSize) -> CGFloat {
        guard isUltra(size) else { return screenRadius }
        return size.height >= screenUltra4.height ? screenRadiusUltra4 : screenRadiusUltra
    }

    // MARK: Espacios

    /// Relleno de la pantalla: 16 arriba y a la derecha, 8 abajo (los botones suben lo que pida la curva: `actionsBottom`);
    /// a la izquierda, 24, que deja pasar el riel (`railContentLeading`).
    public static let padding = EdgeInsets(top: 16, leading: railContentLeading, bottom: 8, trailing: 16)
    /// La franja de los botones es de ancho completo: a la izquierda no la empuja el riel, que termina arriba de ella; queda
    /// a 16, como a la derecha. Es también la orilla de toda página sin riel.
    public static let actionsLeading: CGFloat = 16
    /// El relleno de la pantalla de ese reloj. Una sola regla para la orilla izquierda: con riel, 24 (le deja su lugar); sin
    /// riel (Controles, «¿Terminar?», las listas, «Corregir», el inicio), 16, como a la derecha.
    public static func padding(for size: CGSize, hasRail: Bool = true) -> EdgeInsets {
        hasRail ? padding : EdgeInsets(top: padding.top, leading: actionsLeading, bottom: padding.bottom, trailing: padding.trailing)
    }
    /// La fila de arriba sigue la curva del cristal: entra lo que pida su esquina para que la punta de arriba de la letra
    /// quede a `glassMargin` del cristal (más en el Ultra, más redondo). Devuelve lo que entra además del relleno de la
    /// izquierda.
    public static func topInset(for size: CGSize) -> CGFloat {
        topInset(for: size, leading: padding(for: size).leading)
    }
    /// Lo mismo para una página con otra orilla a la izquierda (las páginas sin riel empiezan a 16, `padding(for:hasRail:)`):
    /// con la de 24, en el Ultra la fila de arriba quedaba a 4 pt del cristal.
    public static func topInset(for size: CGSize, leading: CGFloat) -> CGFloat {
        max(topReach(for: size) - leading, 0)
    }
    /// Lo mismo, a la derecha (la hora en la galería).
    public static func topInsetTrailing(for size: CGSize) -> CGFloat {
        max(topReach(for: size) - padding(for: size).trailing, 0)
    }
    /// Desde la orilla, dónde puede empezar la punta de arriba de la fila de arriba: la de un título apoyado en la línea
    /// base de la hora (lote 6), la más alta que va ahí.
    static func topReach(for size: CGSize) -> CGFloat {
        let r = screenRadius(for: size)
        let y = systemClockBaseline(for: size) - title(for: size) * capHeight   // la punta de arriba de la letra
        let reach = r - glassMargin
        let dy = r - y
        return r - (max(reach * reach - dy * dy, 0)).squareRoot() + 1
    }
    /// Lo alto de una mayúscula, en proporción a su letra (la de SF).
    public static let capHeight: CGFloat = 0.71
    /// Dónde cae la línea base de la hora del sistema, desde arriba de la pantalla (medida en las capturas del simulador).
    /// Excepción del sistema, como `screenRadius`: la pone watchOS. La fila de arriba se apoya en ella (`WatchClockHeader`;
    /// lote 6: con el relleno de 16 en todos, en el Ultra quedaba 3.5 pt más alta que la hora y en el de 42 mm, más baja).
    public static func systemClockBaseline(for size: CGSize) -> CGFloat {
        switch model(size) { case .small: 28; case .regular: 31.5; case .ultra: 34 }
    }
    /// En el reloj de verdad, lo que se deja libre a la derecha de la fila de arriba para la hora del sistema. Solo lo usa
    /// `WatchClockHeader` (lo revisa `WatchGlassRuleTests`).
    public static let systemClockWidth: CGFloat = 46

    // MARK: Las cifras (lote 3: una sola letra para todo número grande, `Font.watchFigure`)

    /// Los tamaños que prueba el número, de mayor a menor, hasta que cabe (un peso de tres cifras en el de 42 mm).
    public static let numberSteps: [CGFloat] = [1, 0.88, 0.76, 0.66, 0.56]
    /// Si la pantalla no cabe a lo alto (letra grande en el de 42 mm), el número grande baja por estos pasos.
    public static let heightSteps: [CGFloat] = [1, 0.85, 0.72, 0.6, 0.5]
    /// La etiqueta de lo que sube («+2 kg») y «Hoy» en la lista (`WatchTag`): crece con la letra (`@ScaledMetric`).
    public static let tag: CGFloat = 12.5
    public static let tagPadding = EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8)
    public static let tagFill: Double = 0.16
    /// Interlineado del número.
    public static let numberLineHeight: CGFloat = 0.95
    /// El renglón que la letra redonda le da a una cifra (1.19 veces su tamaño): de ahí se recorta a `numberLineHeight`.
    public static let numberLeading: CGFloat = 1.19
    /// Lo que sobra arriba y abajo del renglón de un número grande de ese tamaño (el diseño lo junta a 0.95).
    public static func figureTrim(_ size: CGFloat) -> CGFloat { (numberLeading - numberLineHeight) / 2 * size }
    /// Espaciado del número, en em.
    public static let numberTrackingEm: CGFloat = -0.045
    /// La letra más chica del reloj: nada baja de aquí, ni encogiéndose.
    public static let minimumText: CGFloat = 12
    /// Interlineado del texto: cada fila mide 1.4 veces su letra.
    public static let textLineHeight: CGFloat = 1.4

    // MARK: Letra mientras entrenas

    // Cinco papeles, nunca más de tres en una pantalla: el héroe (el número), el segundo número («× 10» debajo del peso), el
    // título (19 a 22, hasta dos renglones), la lectura (16 a 18, blanco al 70 %) y la nota (14 o 15, solo fuera del
    // entrenamiento). Cada uno crece con la letra del reloj (Dynamic Type, con tope por modelo). Nada se corta con «…». Son
    // los mismos papeles fuera del entrenamiento (`Font.watchTitle`, `.watchReading`, `.watchNote`); ya no hay otra escala
    // de letra en el reloj.

    /// Nada por debajo de esto en la serie, los descansos, la pausa y el final, ni encogiéndose.
    public static let trainingMinimumText: CGFloat = 15
    /// Los tres tamaños de reloj, para la letra.
    enum Model { case small, regular, ultra }
    static func model(_ size: CGSize) -> Model {
        isUltra(size) ? .ultra : size.width < screen46.width ? .small : .regular
    }
    /// El héroe: el peso, la cuenta, el pulso, los minutos. SF Compact Rounded seminegrita, cifras de ancho fijo.
    public static func hero(for size: CGSize) -> CGFloat {
        switch model(size) { case .small: 64; case .regular: 76; case .ultra: 80 }
    }
    /// El segundo número («× 10»), debajo del héroe y en su misma orilla izquierda, a 0.6 de él. Es también el tamaño de
    /// toda cifra que no es el héroe: las opciones de la duda, «Corregir», los minutos de «¿Terminar?», la cuenta cuando lo
    /// grande es el ejercicio que sigue.
    public static let secondNumberRatio: CGFloat = 0.6
    /// El límite se aplica después de encoger por ancho y alto. También vale para «× reps» en otra línea.
    static func secondaryFigure(for primarySize: CGFloat) -> CGFloat {
        max(trainingMinimumText, primarySize * secondNumberRatio)
    }
    /// El ajuste final a la línea tampoco puede atravesar el mínimo de lectura.
    static func figureMinimumScale(for size: CGFloat) -> CGFloat {
        max(CenitShrink.number, minimumScale(for: size))
    }
    /// El segundo número de ese reloj.
    public static func secondNumber(for size: CGSize) -> CGFloat { secondaryFigure(for: hero(for: size)) }
    /// El título: el ejercicio, «Descanso», «Baja a 110», «En pausa», «Terminaste».
    public static func title(for size: CGSize) -> CGFloat {
        switch model(size) { case .small: 19; case .regular: 21; case .ultra: 22 }
    }
    /// La lectura: lo que sigue, «van 1:34 de 2:00», «Llevas 5 de 16», los botones; también «kg».
    public static func reading(for size: CGSize) -> CGFloat {
        switch model(size) { case .small: 16; case .regular: 17; case .ultra: 18 }
    }
    /// La lectura va en blanco al 70 %.
    public static let readingColor = HexColor(0xFFFFFF, opacity: 0.7)
    /// La nota: solo fuera del entrenamiento (el inicio, las listas).
    public static func note(for size: CGSize) -> CGFloat { model(size) == .small ? 14 : 15 }
    /// Si el título no cabe en un renglón, baja de 2 en 2 hasta 15; si ni así, va en dos renglones a su tamaño.
    public static let titleStep: CGFloat = 2

    /// Lo más grande que se deja crecer la letra en el de 46 mm y el Ultra.
    public static let maxDynamicType: DynamicTypeSize = .xxLarge
    /// En el de 42 mm la letra crece un paso menos: con XXL, el descanso y «¿Cuántas reps?» ya no caben y el aro y el texto
    /// llegan al cristal (la prueba del halo lo midió).
    public static let maxDynamicTypeSmall: DynamicTypeSize = .xLarge
    /// Lo más grande que se deja crecer la letra en la pantalla de ese tamaño.
    public static func maxDynamicType(for size: CGSize) -> DynamicTypeSize {
        size.width < screen46.width ? maxDynamicTypeSmall : maxDynamicType
    }

    // MARK: Botones

    /// Alto de los botones de abajo; el radio es la mitad (cápsula).
    public static let buttonHeight: CGFloat = 44
    public static let buttonSpacing: CGFloat = 8
    /// Con dos botones, el principal (en el color del tipo) es 1.4 veces el secundario.
    public static let primaryButtonWeight: Double = 1.4
    /// Con aire: en el trío los lados son círculos justos para «−30» y el de en medio se lleva el resto, con su aire;
    /// ningún botón es más alto que ancho. Crecen a 38 y 44 (`buttonHeight`) para atinarles, y el número va más delgado, más
    /// chico y en gris: respira en su círculo y «Seguir» queda como el principal.
    public static func trioSide(for size: CGSize) -> CGFloat { model(size) == .small ? 38 : buttonHeight }
    /// La letra de «−30» y «+30».
    public static func trioNumber(for size: CGSize) -> CGFloat { model(size) == .small ? 15 : 16 }
    /// El aire entre los tres (en los relojes chicos, lo que cabe con «Seguir» entero).
    public static func trioSpacing(for size: CGSize) -> CGFloat { model(size) == .small ? 4 : 5 }
    /// El aire mínimo entre la palabra y la orilla de una cápsula, a cada lado: si no cabe con él, se encoge hasta 15 pt (y
    /// si ni así, la prueba de las pantallas falla). Lote 6: el de toda forma redonda (`roundAir`); con 5 o 7, fuera de la
    /// escala, «Terminar en el reloj» quedaba a 6 pt de la curva en el de 42 mm.
    public static func pillAir(for size: CGSize) -> CGFloat { roundAir(radius: buttonHeight / 2) }
    /// La única excepción: el botón de en medio del trío en el de 42 mm lleva lo justo para no entrar en la curva de su
    /// cápsula. En los demás relojes, `pillAir`.
    public static func trioAir(for size: CGSize) -> CGFloat {
        model(size) == .small ? cornerClearance(radius: trioSide(for: size) / 2) : pillAir(for: size)
    }
    /// En un círculo la palabra va al centro, donde es más ancho: le basta menos aire.
    public static let circleAir: CGFloat = 1
    /// Un botón o una tecla que ahora no hace nada («−30» cuando ya no quita, «Deshacer» sin nada que deshacer). El único
    /// apagado del reloj.
    public static let disabledOpacity: Double = 0.4
    /// Al tocar, todo botón, tecla y enlace se hunde igual (`watchPressed`, como en el iPhone).
    public static let pressedScale: CGFloat = 0.96
    public static let pressedOpacity: Double = 0.7

    // MARK: Color (fondo negro siempre)

    public static let background = HexColor(0x000000)
    public static let label = HexColor(0xFFFFFF)
    /// Texto de apoyo (gris al 55 %). El único gris de texto (el de 50 % se fundió aquí).
    public static let secondary = HexColor(0xEBEBF5, opacity: 0.55)
    /// El botón principal va en el color del tipo con letra casi negra.
    public static let primaryButtonLabel = HexColor(0x0B0B0C)
    /// El rojo de lo que deshace, uno solo: «Terminar», «Descartar», «No guardar», «No fue una serie». El rojo del pulso
    /// (`pulse`) es solo del corazón.
    public static let destructive = HexColor(0xFF6B6B)
    /// El fondo suave de un botón o una tecla con color (`WatchButtonRole.tinted`): «Pausar»
    /// en el color del tipo, «Terminar» en rojo; el color al 22 %, con la palabra en el color entero.
    public static let tintFill: Double = 0.22
    /// Las líneas finas que separan (lo que sigue en el descanso, la lista del inicio, el resumen).
    public static let hairline = HexColor(0xFFFFFF, opacity: 0.14)
    public static let hairlineWidth: CGFloat = 0.6
    /// El punto de una serie que falta.
    public static let pendingDot = HexColor(0xFFFFFF, opacity: 0.35)

    // MARK: Color de los datos (los mismos significados del iPhone)

    /// El oro de los récords: `CenitColor.Topic.records` en oscuro.
    public static let record = HexColor(0xF2C66D)
    /// Un aviso («Sin conexión», «aquí no cuenta»): en blanco, con su ícono (sin ámbar; el oro es solo de los récords).
    public static let review = HexColor(0xFFFFFF)
    /// Todo aviso dice qué pasó con un símbolo antes del título, en blanco (el de éxito puede ir en el color de la rutina):
    /// sin iPhone, sin Salud, descartado, guardado.
    public static let phoneNoticeSymbol = "iphone.slash"
    public static let healthOffSymbol = "heart.slash"
    public static let discardSymbol = "trash"
    public static let successSymbol = "checkmark.circle.fill"
    /// El récord posible, «Otra serie» y «Aquí solo marco el final» también tienen su símbolo: a los `noticeFullSeconds` el
    /// aviso queda como ese símbolo junto a «2 de 3».
    public static let recordSymbol = "trophy.fill"
    public static let setAddedSymbol = "plus"
    public static let onlyEndSymbol = "hand.tap"
    /// «✓ Serie 3» lleva esta palomita (en el color del tipo) sobre el gris liso: ya no parece un botón por tocar.
    public static let markedSymbol = "checkmark"
    /// La escala de intensidad (de azul a rojo): zonas 1 a 5; la 5 es el pulso. La de `CenitColor.Intensity` en oscuro. La
    /// zona 3 es limón, ya no casi el oro de los récords.
    public static let intensity: [HexColor] = [HexColor(0x6EC6FF), HexColor(0x8FD19E), HexColor(0xE0E66E), HexColor(0xFFA45C),
                                               HexColor(0xFF6161)]
    public static var pulse: HexColor { intensity[intensity.count - 1] }
    /// La barra de zonas del descanso: cinco tramos; el de ahora entero y los demás tenues.
    public static let zoneBarHeight: CGFloat = 5
    public static let zoneBarSpacing: CGFloat = 2
    public static let zoneBarWidth: CGFloat = 40
    public static let zoneOffOpacity: Double = 0.3

    // MARK: Botones lisos y brillo

    /// En el fondo negro el vidrio no tiene qué reflejar y se ve gris con brillito. Los botones van lisos: el principal en
    /// el color del tipo, «Terminar» y «Pausar» en su tono suave, y el resto en este gris (el de los botones de Apple en el
    /// reloj). El único gris de relleno: botones, teclas, filas, la fila de ahora en la rutina y el campo elegido en
    /// «Corregir».
    public static let buttonFill = HexColor(0x2C2C2E)
    /// La orilla de luz que le queda al riel (el riel no es botón).
    public static let glassEdge = HexColor(0xFFFFFF, opacity: 0.32)
    public static let glassEdgeWidth: CGFloat = 1
    /// El brillo de arriba del fondo, en el color del momento (el tipo en la serie, la zona en el descanso por pulso, oro al
    /// final): qué tan fuerte arriba y hasta dónde baja (en proporción a la altura).
    public static let glowOpacity: Double = 0.30
    public static let glowReach: CGFloat = 0.62

    // MARK: Con la muñeca abajo

    /// Lo que se apaga el número y el texto con la pantalla siempre encendida (el brillo se apaga del todo).
    public static let reducedOpacity: Double = 0.62
    /// El contorno del botón con la muñeca abajo.
    public static let reducedButtonStroke = HexColor(0xFFFFFF, opacity: 0.3)

    // MARK: Hoy, el resumen y la rutina

    /// Cuántos ejercicios se ven en "Hoy toca" antes de "+N más" (al menos uno, siempre).
    public static let idleExercises = 2

    // MARK: Las páginas

    /// Entre los renglones de una lista del reloj.
    public static let listSpacing: CGFloat = 4
    /// Alto de un enlace sin cápsula ("No fue una serie").
    public static let linkHeight: CGFloat = 28
    /// «Usar 75 kg» en el descanso.
    public static let offerHeight: CGFloat = 36
    /// El toque del enlace crece hacia arriba solo el aire que lo separa del botón (`gapM`): no se encima con él.
    public static let linkTouchAbove: CGFloat = gapM
    /// Y hacia abajo lo que falta para 44 (`buttonHeight`), dentro del margen de abajo (12).
    public static let linkTouchBelow: CGFloat = buttonHeight - linkHeight - linkTouchAbove
    /// Lo que crece el toque, arriba y abajo, de algo que se ve más bajo que 44 (`buttonHeight`): «Usar 75 kg», el trío del
    /// reloj chico y el nombre del ejercicio.
    public static func touchAir(for height: CGFloat) -> CGFloat { max(0, (buttonHeight - height) / 2) }
    /// Lo más bajo que queda el nombre del ejercicio: un renglón de la letra más chica con que se escribe.
    public static let exerciseLine: CGFloat = trainingMinimumText * numberLeading
    /// Antes de lo que no es para entrenar (al fondo de «Tus rutinas», en Debug), un espacio grande.
    public static let footerGap: CGFloat = 24

    // MARK: Marcar la serie

    /// Lo que se queda "Récord · Press inclinado" al empezar el descanso.
    public static let recordSeconds: TimeInterval = 10
    /// Lo que se queda "✓ Serie 3" en el botón.
    public static let markedSeconds: TimeInterval = 1.2
    /// "Se guarda en tu reloj" se ve estos segundos al quedarse sin iPhone.
    public static let noticeSeconds: TimeInterval = 6
    /// Un aviso en la serie se lee completo en lugar del ejercicio estos segundos; luego vuelve el nombre y el aviso queda
    /// como su símbolo junto a «2 de 3».
    public static let noticeFullSeconds: TimeInterval = 3
    public static let primaryRespite: TimeInterval = 0.6
    /// Hasta dónde sube la cuenta del sistema en un descanso abierto con la muñeca abajo (después, «--»).
    public static let openRestCountLimit: TimeInterval = 3 * 3600

    // MARK: El riel

    /// Nada (riel, texto ni botón) a menos de esto del cristal, en ningún reloj. Lo mide `WatchRailTests` con los pixeles.
    public static let glassMargin: CGFloat = 6
    /// El riel va a la izquierda (la corona y el botón están a la derecha): su orilla de afuera entra 8 pt, mide 8 de ancho
    /// y entre tramo y tramo deja 4, con las esquinas redondas.
    public static let railInset: CGFloat = 8
    public static let railWidth: CGFloat = 8
    public static let railGap: CGFloat = 4
    /// Entre el riel y el texto: nunca se enciman.
    public static let railContentGap: CGFloat = 8
    /// Donde empieza el contenido: después del riel y su aire.
    public static let railContentLeading: CGFloat = railInset + railWidth + railContentGap
    /// Arriba y abajo, el riel para donde empieza la curva del cristal, con este aire de más.
    public static let railEndAir: CGFloat = 1
    /// El riel termina 8 pt arriba de los botones.
    public static let railActionsGap: CGFloat = 8
    /// La que falta, en blanco (nunca el color del tipo apagado). Auditoría del reloj: al 14 % los tramos que faltan no se
    /// distinguían del fondo a la distancia del brazo; al 30 %, como los puntos que esperan, se cuentan sin competir con los
    /// hechos.
    public static let railPending = HexColor(0xFFFFFF, opacity: 0.30)
    /// La de ahora: contorno de 1 pt y relleno que respira de 55 a 100 % y de regreso en 2.4 s (con Reducir movimiento,
    /// quieto a 55 %).
    public static let railCurrentLow: Double = 0.55
    public static let railBreath: TimeInterval = 2.4
    /// El respiro del riel, de los puntos que esperan y del tiempo en la pausa: ida y vuelta en `railBreath`.
    public static let breath = Animation.easeInOut(duration: railBreath / 2).repeatForever(autoreverses: true)
    /// En la pausa el tiempo respira suave, de entero a esto (quieto, entero, con la muñeca abajo o Reducir movimiento).
    public static let pauseBreathLow: Double = 0.6
    /// El cambio de pantalla (serie, descanso, inicio, final), 0.25 s con porqué; nada con Reducir movimiento.
    public static let screenChange = Animation.easeInOut(duration: 0.25)
    /// Entre pantallas, la que se va sale primero y la nueva entra después: los números grandes del descanso y de la serie
    /// no están en el mismo lugar y, encimados, se leían dos a la vez.
    public static let screenOutDuration: TimeInterval = 0.1
    public static let screenInDelay: TimeInterval = 0.1
    public static let screenOut = Animation.easeIn(duration: screenOutDuration)
    public static let screenIn = Animation.easeOut(duration: 0.15).delay(screenInDelay)
    public static var screenSwap: AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.98)).animation(screenIn),
                    removal: .opacity.animation(screenOut))
    }
    /// El brillo de arriba llega y se va.
    public static let glowChange = Animation.easeOut(duration: 0.3)
    public static let railStroke: CGFloat = 1
    /// Con la muñeca abajo, el riel al 50 %.
    public static let railReducedOpacity: Double = 0.5
    public static let railMuted = HexColor(0x8E8E95)

    /// La franja del riel en una pantalla de ese tamaño: arriba para donde su punta redonda quedaría a `glassMargin` del
    /// cristal en la esquina de ese reloj (el Ultra, más redondo, lo deja más corto); abajo, `railActionsGap` arriba de los
    /// botones (`actionsTop`, desde arriba de la pantalla) o, sin ellos, lo mismo que arriba.
    public static func railFrame(for size: CGSize, actionsTop: CGFloat? = nil) -> CGRect {
        let r = screenRadius(for: size)
        let cap = railWidth / 2
        let reach = r - glassMargin - cap                     // del centro de la esquina al centro de la punta del riel
        let dx = r - railInset - cap
        let dy = (max(reach * reach - dx * dx, 0)).squareRoot()
        let top = r - dy - cap + railEndAir
        let bottom = min(size.height - top, actionsTop.map { $0 - railActionsGap } ?? .infinity)
        return CGRect(x: railInset, y: top, width: railWidth, height: max(bottom - top, 0))
    }

    /// Entre los botones de abajo y el cristal, además de `glassMargin`.
    public static let actionsGlassAir: CGFloat = 2

    /// Dónde va la orilla de abajo de los botones, medido desde abajo, para que sus esquinas redondas (a la izquierda con el
    /// riel y a la derecha con el relleno de ese reloj) queden a `glassMargin` + `actionsGlassAir` del cristal; nunca menos
    /// que el relleno de abajo.
    public static func actionsBottom(for size: CGSize, height: CGFloat) -> CGFloat {
        let r = screenRadius(for: size)
        let cap = height / 2                                  // la esquina del botón es media altura
        let reach = r - glassMargin - actionsGlassAir - cap
        let insets = padding(for: size)
        return [actionsLeading, insets.trailing].map { side in
            let dx = r - side - cap
            guard dx > 0 else { return padding.bottom }
            let dy = (max(reach * reach - dx * dx, 0)).squareRoot()
            return r - cap - dy
        }.reduce(padding.bottom, max)
    }

    // MARK: Las marcas

    /// El doble toque: un punto dentro de un aro, al 50 %.
    public static let doubleTapMark: CGFloat = 13
    public static let doubleTapStroke: CGFloat = 1.3
    public static let doubleTapDotInset: CGFloat = 0.32
    public static let doubleTapOpacity: Double = 0.5
    public static let doubleTapSpacing: CGFloat = 8
    /// La corona: una barra fina a la derecha, a su altura, a la misma distancia del cristal que el riel.
    public static let crownMarkWidth: CGFloat = 3
    public static let crownMarkHeight: CGFloat = 24
    public static func crownMarkEdge(for size: CGSize) -> CGFloat { railInset }
    public static let crownMarkY: CGFloat = 0.36
    /// La escala que gira con la corona (las reps de alrededor).
    public static let dialSize: CGFloat = 12
    public static let dialCurrent: CGFloat = 15
    public static let dialSpacing: CGFloat = 2
    /// Los números de la corona: a la izquierda de su marca, con su aire.
    public static func dialTrailing(for size: CGSize) -> CGFloat { crownMarkEdge(for: size) + crownMarkWidth / 2 + gapS + gapXS }
    public static let dialTop: CGFloat = 54
    /// Lo que el número grande (y su renglón) deja libre a la derecha para la escala de la corona: no se enciman.
    /// Dos cifras a `dialCurrent` caben en 1.3 em.
    public static func dialReserve(for size: CGSize) -> CGFloat {
        max(0, dialTrailing(for: size) + dialCurrent * 1.3 + gapS - padding(for: size).trailing)
    }
    public static let dialFar = HexColor(0xEBEBF5, opacity: 0.16)
    public static let dialNear = HexColor(0xEBEBF5, opacity: 0.32)

    // MARK: Piezas

    /// Las dos opciones cuando el reloj duda: la cifra es el segundo número de ese reloj; la tecla crece si con la letra
    /// grande no cabe «probable».
    public static let choiceHeight: CGFloat = 78
    public static let choiceRadius: CGFloat = 22
    /// Lote 6: el aire a los lados de la cifra y de «probable» (con 4, «probable» entraba en la curva de la tecla).
    public static var choiceAir: CGFloat { roundAir(radius: choiceRadius) }
    /// Las teclas de Controles (cuadradas): ícono arriba y la palabra abajo, que siempre aparta dos renglones (en el reloj
    /// «Otra serie» y «Saltar ejercicio» van en dos; en la Mac, la letra es más angosta y cabían en uno: la prueba no lo
    /// veía). Lote 3: en el de 42 mm, teclas más bajas, con el ícono, la palabra y su aire a la medida de ese reloj, para
    /// que «Terminar» no quede al ras abajo.
    public static func tileHeight(for size: CGSize) -> CGFloat { model(size) == .small ? 48 : 60 }
    public static let tileRadius: CGFloat = 18
    /// El aire dentro de la tecla: el mismo en todos los relojes, y nunca menos que lo que ocupa la curva de su esquina
    /// (lote 5: con 4 en el de 42 mm, «Deshacer» y «Otra serie» se salían hacia la curva). Lo cuida `WatchTileTests`.
    public static func tilePadding(for size: CGSize) -> CGFloat { roundAir(radius: tileRadius) }
    /// Lo que la curva de una esquina redonda se come hacia adentro, en la diagonal: lo mínimo de aire para un texto que
    /// va pegado a esa esquina.
    public static func cornerClearance(radius: CGFloat) -> CGFloat { radius * (1 - 1 / 2.squareRoot()) }
    /// Lote 6, el aire de todo texto dentro de una forma redonda (teclas, cápsulas, filas, las opciones de la duda): 8, y
    /// más si la curva de su esquina se come más. Lo cuida `WatchTileTests`.
    public static func roundAir(radius: CGFloat) -> CGFloat { max(gapM, cornerClearance(radius: radius)) }
    public static func tileLabel(for size: CGSize) -> CGFloat { model(size) == .small ? minimumText : 13 }
    /// Lote 6: en el de 42 mm, 12 (con 14 y el aire de 8, la tecla crecía y «Terminar» quedaba al ras abajo).
    public static func tileIcon(for size: CGSize) -> CGFloat { model(size) == .small ? minimumText : 17 }
    /// Entre las teclas: en el de 42 mm, 4 (8 en los demás).
    public static func tileSpacing(for size: CGSize) -> CGFloat { model(size) == .small ? gapS : buttonSpacing }
    /// Un renglón de lista (`WatchListRow`): una rutina, «Libre», un ejercicio, la rutina en sesión.
    public static let rowRadius: CGFloat = 14
    public static let rowPadding = EdgeInsets(top: gapM, leading: roundAir(radius: rowRadius), bottom: gapM,
                                              trailing: roundAir(radius: rowRadius))
    public static let rowDot: CGFloat = 7
    public static let rowDotStroke: CGFloat = 1.3
    public static let rowDotSpacing: CGFloat = 4
    /// Lo hecho en la rutina en sesión: el punto lleno, más tenue.
    public static let rowDoneOpacity: Double = 0.55
    /// Más de seis puntos no caben junto al nombre.
    public static let rowDotsMax = 6
    /// Los puntos que esperan («Conectando…», «Terminando…»): respiran al ritmo del riel.
    public static let waitingDot: CGFloat = 5
    /// Entre las piezas de una pantalla: solo 2, 4, 8, 16 y 24 (lote 3: el 10 y el 6 se fueron; lo revisa
    /// `WatchGlassRuleTests`).
    public static let gapXS: CGFloat = 2
    public static let gapS: CGFloat = 4
    /// El grosor del subrayado del número que se corrige con la corona.
    public static let editableUnderline: CGFloat = 3
    public static let gapM: CGFloat = 8
    public static let gapL: CGFloat = 16
}

extension Color {
    /// Un color del reloj (siempre el mismo: el reloj es oscuro).
    public init(watch c: HexColor) { self.init(c) }
}
