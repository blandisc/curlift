import SwiftUI
import WebKit
import CenitDesign

/// Los videos de técnica arriba de la ficha. El primero grande, 16:9 a todo el ancho, con su miniatura y ▶; debajo
/// «Demostración · canal». Los de apoyo (hasta dos más: OPEX arriba, StrengthLog y PureGym abajo), tarjetas chicas con
/// nuestro nombre del ejercicio y el canal; al tocar una sube al lugar grande y se reproduce. Si uno falla, salta solo al
/// siguiente; si ya no queda ninguno, abre YouTube. Se reproduce dentro, con el reproductor oficial de YouTube; nunca se
/// descarga.
struct FichaVideos<Figure: View>: View {
    /// FA: el video principal y, deslizando a la izquierda, la animación.
    private let figure: Figure?
    @State private var page = 0
    /// Los del ejercicio en el orden del catálogo: de aquí sale el siguiente si uno falla.
    private let videos: [ExerciseVideo]
    /// Nuestro nombre del ejercicio (el título del video está en inglés y no se muestra).
    private let name: String
    /// El orden de lo que se ve: el primero va grande.
    @State private var order: [ExerciseVideo]
    /// El que suena (nil: la miniatura).
    @State private var playing: String?
    /// Los que fallaron al reproducirse: ya no se vuelven a ofrecer.
    @State private var unavailable = false
    /// Antes de aceptar no se le pide nada a YouTube: ni la portada ni el reproductor.
    @AppStorage(YouTubeTerms.acceptedKey) private var accepted = false
    /// El reproductor arranca solo, y YouTube lo permite si se ve más de la mitad: si se eligió desde abajo, espera a que
    /// la ficha suba. Ya arrancado, seguir leyendo no lo quita.
    @State private var onScreen = true
    @State private var started: String?
    @State private var failed: Set<String> = []
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// El alto del nombre y del video, para decidir si el nombre cabe encima (`FichaHeroLayout`).
    @State private var labelHeight: CGFloat = 0
    @State private var stageHeight: CGFloat = 0
    /// Lo que el sistema ocupa a los lados (la columna de la hora en el Duo cerrado): el texto y los botones no entran ahí.
    @Environment(\.fichaSides) private var sides

    /// Sin los de apoyo debajo (la ficha los lista en Técnica y los manda aquí con `pick`).
    private let showsExtras: Bool
    /// El video de apoyo que se tocó en otro lado: sube al lugar grande y se reproduce.
    @Binding private var pick: String?

    /// Portada a todo el ancho, sin caja, con el nombre encima del degradado y el cambio
    /// video ↔ animación con íconos en la esquina. Nil: la forma de antes.
    private let label: AnyView?
    /// Con esquinas (en la columna del Duo abierto); de orilla a orilla, sin ellas.
    private let rounded: Bool
    /// Si hay botones flotando encima de la portada (en la Biblioteca); en la hoja la barra va arriba, aparte.
    private let floatingBar: Bool
    /// El que está arriba, para marcarlo en «Más videos».
    @Binding private var current: String?

    init(videos: [ExerciseVideo], name: String, showsExtras: Bool = true, pick: Binding<String?> = .constant(nil),
         current: Binding<String?> = .constant(nil), label: AnyView? = nil, rounded: Bool = true,
         floatingBar: Bool = false, card: Bool = false, shown: Binding<Int> = .constant(0),
         @ViewBuilder figure: () -> Figure) {
        self.card = card
        _shown = shown
        self.label = label
        self.rounded = rounded
        self.floatingBar = floatingBar
        _current = current
        self.showsExtras = showsExtras
        _pick = pick
        self.figure = figure()
        self.videos = videos
        self.name = name
        _order = State(initialValue: videos)
    }

    /// El video como tarjeta, sin nada encima (el nombre va arriba, en la ficha).
    private let card: Bool
    /// En la tarjeta, qué se ve (0 video, 1 figura) lo elige el ícono junto al nombre, en la ficha.
    @Binding private var shown: Int

    var body: some View {
        if card { cardBody } else if let label { heroBody(label) } else { plainBody }
    }

    // MARK: Tarjeta

    /// Una tarjeta con esquinas, el video arriba sin botones ni degradados encima y, en su pie, el canal y Video/Figura.
    /// Reproducir no cambia su tamaño: el texto de la ficha nunca se mueve.
    @ViewBuilder
    private var cardBody: some View {
        if let hero = order.first {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Group {
                    if let figure {
                        TabView(selection: $shown) {
                            stage(hero).tag(0)
                            figure.tag(1)
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        .onChange(of: shown) { _, now in if now != 0 { playing = nil } }
                    } else {
                        stage(hero)
                    }
                }
                .aspectRatio(ExerciseVideo.aspect, contentMode: .fit)
                .frame(maxWidth: .infinity, minHeight: ExerciseVideo.minimumPlayer)
                // Sin pie. Video/Figura chico en la esquina de abajo a la derecha; el ▶ es una pastilla abajo a la izquierda
                // (`cardPlay`), así no tapa a la persona. Mientras suena, nada encima.
                .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                .onScrollVisibilityChange(threshold: 0.5) { visible in
                    onScreen = visible
                    if visible { started = playing }
                }
                // Con letra de accesibilidad no cabría en el recuadro y el botón quedaría escondido.
                if !accepted, typeSize.isAccessibilitySize { consentText.fixedSize(horizontal: false, vertical: true) }
                YouTubeNotice()
            }
            .onChange(of: playing) { _, now in started = onScreen ? now : nil }
            .onAppear { current = hero.id }
            .onChange(of: order.first?.id) { _, now in current = now }
            .onChange(of: pick, initial: true) { _, picked in
                guard let picked, let video = videos.first(where: { $0.id == picked }) else { return }
                bring(video)
                pick = nil
            }
            .onDisappear { playing = nil }
        }
    }

    /// Video / Figura en el pie de la tarjeta: chico y gris, el activo apenas más claro (no blanco sólido).
    private var cardToggle: some View {
        HStack(spacing: 0) {
            ForEach([0, 1], id: \.self) { value in
                Button {
                    withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { page = value }
                } label: {
                    Text(value == 0 ? "Video" : "Figura")
                        .cenitFont(.meta, weight: page == value ? .semibold : .regular)
                        .foregroundStyle(page == value ? CenitColor.label : CenitColor.secondaryLabel)
                        .padding(.horizontal, CenitSpacing.group)
                        .padding(.vertical, CenitSpacing.inline)
                        .background(page == value ? CenitColor.fill : .clear, in: Capsule())
                        // Se ve chica; se toca con 44 pt.
                        .contentShape(Rectangle().inset(by: -CenitSpacing.item)) // diseño: libre — toque de 44 pt en un control chico
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: page)
                .accessibilityAddTraits(page == value ? .isSelected : [])
                .accessibilityIdentifier(value == 0 ? "ficha.verVideo" : "ficha.verAnimacion")
            }
        }

    }

    // MARK: Portada

    @ViewBuilder
    private func heroBody(_ label: AnyView) -> some View {
        if let hero = order.first {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                ZStack(alignment: .bottom) {
                    Group {
                        if let figure {
                            TabView(selection: $page) {
                                stage(hero).tag(0)
                                figure.tag(1)
                            }
                            .tabViewStyle(.page(indexDisplayMode: .never))
                            .onChange(of: page) { _, now in if now != 0 { playing = nil } }
                        } else {
                            stage(hero)
                        }
                    }
                    .aspectRatio(ExerciseVideo.aspect, contentMode: .fit)
                    .frame(maxWidth: .infinity, minHeight: ExerciseVideo.minimumPlayer)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stageHeight = $0 }
                    // Con el nombre encima, la imagen se desvanece abajo hacia la página (con su textura): sin la
                    // orilla negra de una caja sobre el fondo.
                    .mask {
                        LinearGradient(stops: [.init(color: .black, location: 0),
                                               .init(color: .black, location: nameOverVideo ? 0.3 : 1),
                                               // Ya sin imagen donde empieza el nombre: el letrero impreso no se asoma.
                                               .init(color: .black.opacity(nameOverVideo ? 0 : 1), location: nameOverVideo ? 0.66 : 1)],
                                       startPoint: .top, endPoint: .bottom)
                    }
                    if nameOverVideo {
                        // El degradado que funde la portada con la página; el nombre va encima. Mientras suena el video,
                        // se quita para no tapar sus controles y el nombre baja.
                        // Llega a casi opaco antes del nombre: los títulos impresos en la miniatura no se leen debajo.
                        heroFooter(label)
                            .padding(.horizontal, rounded ? CenitSpacing.group : CenitSpacing.screenMargin)
                            .padding(rounded ? EdgeInsets() : sides)
                            .padding(.top, FichaHeroLayout.fade)
                            .padding(.bottom, CenitSpacing.item)
                            // Opaco detrás del nombre (mida lo que mida la portada) y se desvanece arriba de él.
                            .background {
                                // Casi opaco ya donde empieza el nombre: el letrero impreso en la miniatura no se asoma.
                                LinearGradient(stops: [.init(color: CenitColor.background.opacity(0), location: 0),
                                                       .init(color: CenitColor.background.opacity(CenitAlpha.scrim), location: 0.3),
                                                       .init(color: CenitColor.background.opacity(CenitAlpha.scrim), location: 0.75),
                                                       .init(color: CenitColor.background.opacity(0), location: 1)],
                                               startPoint: .top, endPoint: .bottom)
                                    .allowsHitTesting(false)
                            }
                    }
                }
                .overlay(alignment: .top) {
                    // Los botones flotantes de arriba siempre quedan sobre oscuro, aunque la miniatura traiga un logo.
                    // Un velo, no una cortina: arriba deja ver la miniatura (antes empezaba opaco y, con el degradado del
                    // nombre, tapaba casi todo el video en el iPhone y el Duo cerrado). Sin botones encima, solo funde la
                    // orilla con la página para que la portada no empiece con un corte duro.
                    if playing == nil {
                        LinearGradient(colors: [CenitColor.background.opacity(floatingBar ? CenitAlpha.scrim : CenitAlpha.scrimSoft / 2),
                                                CenitColor.background.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: floatingBar ? Self.topFade : Self.edgeFade)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    // Video ↔ animación arriba a la derecha, bajo «⋯»: el nombre usa todo el ancho, esté encima o
                    // debajo (debajo, el par lo angostaba a la mitad). Mientras suena, baja junto al nombre.
                    if figure != nil, playing == nil {
                        modeToggle
                            .padding(.top, floatingBar ? Self.toggleTop : CenitSpacing.group)
                            .padding(.trailing, rounded ? CenitSpacing.group : CenitSpacing.screenMargin)
                            .padding(.trailing, rounded ? 0 : sides.trailing)
                    }
                }
                .cenitClip(RoundedRectangle(cornerRadius: rounded ? CenitRadius.row : 0, style: .continuous))
                // Mientras suena, o con letra de accesibilidad (encima no cabría), el nombre va debajo.
                if !nameOverVideo {
                    heroFooter(label)
                        .padding(.horizontal, rounded ? 0 : CenitSpacing.screenMargin)
                        .padding(rounded ? EdgeInsets() : sides)
                }
            }
            .onAppear { current = hero.id }
            .onChange(of: order.first?.id) { _, now in current = now }
            .onChange(of: pick, initial: true) { _, picked in
                guard let picked, let video = videos.first(where: { $0.id == picked }) else { return }
                bring(video)
                pick = nil
            }
            .onDisappear { playing = nil }
        }
    }

    /// El nombre va encima del video solo si cabe en su parte de abajo (`FichaHeroLayout`); mientras suena, con letra de
    /// accesibilidad o con un nombre largo en una pantalla angosta, va debajo y el video se ve entero.
    private var nameOverVideo: Bool {
        playing == nil && !unavailable && !typeSize.isAccessibilitySize
            && FichaHeroLayout.nameOverVideo(label: labelHeight, video: stageHeight)
    }

    private func heroFooter(_ label: AnyView) -> some View {
        HStack(alignment: .bottom, spacing: CenitSpacing.group) {
            label.frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { labelHeight = $0 }
            if figure != nil, playing != nil { modeToggle }
        }
    }

    /// Video ↔ animación con dos íconos; VoiceOver dice «Video» y «Animación».
    private var modeToggle: some View {
        HStack(spacing: CenitSpacing.item) {
            // Una película, no ▶: el ▶ es el del centro, que reproduce; aquí solo se elige qué se ve.
            modeButton(0, systemImage: "film", title: Text("Video"))
            modeButton(1, systemImage: "figure.strengthtraining.traditional", title: Text("Animación"))
        }
        // El ícono no crece más que su círculo con letra muy grande.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func modeButton(_ value: Int, systemImage: String, title: Text) -> some View {
        Button {
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) { page = value }
        } label: {
            Image(systemName: systemImage)
                .cenitIcon(.inButton)
                // El activo, ícono oscuro sobre blanco en claro y en oscuro: con el color de la página se perdía en claro.
                .foregroundStyle(page == value ? CenitColor.Hero.scrim.color : CenitColor.onImageLabel)
                .frame(width: CenitButtonHeight.minTapTarget, height: CenitButtonHeight.minTapTarget)
                // Los dos del mismo tamaño y con fondo; el activo, relleno.
                .background(page == value ? CenitColor.onImageLabel : CenitColor.imageLabel, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(page == value ? .isSelected : [])
        .accessibilityIdentifier(value == 0 ? "ficha.verVideo" : "ficha.verAnimacion")
    }

    /// El velo arriba, bajo los botones flotantes.
    private static var topFade: CGFloat { CenitSpacing.xxl * 3 }  // diseño: libre — alto del velo de arriba
    /// Sin botones encima, el fundido corto de la orilla de arriba.
    private static var edgeFade: CGFloat { CenitSpacing.xxl }  // diseño: libre — fundido de la orilla de arriba de la portada
    /// El par video/animación queda bajo el botón «⋯».
    private static var toggleTop: CGFloat { CenitButtonHeight.minTapTarget + CenitSpacing.l }  // diseño: libre — bajo la barra flotante


    // MARK: La forma de antes

    private var plainBody: some View {
        VStack(alignment: .leading, spacing: CenitSpacing.group) {
            if let hero = order.first {
                VStack(alignment: .leading, spacing: CenitSpacing.item) {
                    if let figure {
                        TabView(selection: $page) {
                            stage(hero).tag(0)
                            figure.tag(1)
                        }
                        .tabViewStyle(.page(indexDisplayMode: .never))
                        // El alto del video (16:9, al menos 200 por YouTube); con 250 fijos sobraban ~25 arriba y abajo del
                        // video y el selector quedaba lejos.
                        .aspectRatio(ExerciseVideo.aspect, contentMode: .fit)
                        .frame(maxWidth: .infinity, minHeight: ExerciseVideo.minimumPlayer)
                        // Al pasar a la animación, el video se detiene.
                        .onChange(of: page) { _, now in if now != 0 { playing = nil } }
                        // Dos pestañas con nombre bajo el video en lugar de los puntitos (que no decían qué era cada uno).
                        // Deslizar sigue funcionando.
                        Picker(selection: $page) {
                            Text("Video").tag(0)
                            Text("Animación").tag(1)
                        } label: { Text("Ver") }
                        .pickerStyle(.segmented)
                        .frame(minHeight: CenitButtonHeight.minTapTarget)
                    } else {
                        stage(hero)
                    }
                }
            }
            // Los de apoyo, lado a lado y chicos, para que el nombre y tus datos queden a la vista bajo el video (en columna
            // empujaban el nombre fuera de la pantalla).
            if showsExtras, order.count > 1 {
                HStack(alignment: .top, spacing: CenitSpacing.item) {
                    ForEach(order.dropFirst()) { video in card(video) }
                }
            }
        }
        // Al cerrar la ficha o ir a otra pantalla, se detiene.
        .onDisappear { playing = nil }
        .onChange(of: pick, initial: true) { _, picked in
            guard let picked, let video = videos.first(where: { $0.id == picked }) else { return }
            bring(video)
            pick = nil
        }
    }

    /// La caja grande: la miniatura con ▶ o, tras el toque, el reproductor en su lugar.
    private func stage(_ video: ExerciseVideo) -> some View {
        Color.clear
            .aspectRatio(ExerciseVideo.aspect, contentMode: .fit)
            // YouTube pide un reproductor de al menos 200 × 200 pt: a lo ancho del iPhone, 16:9 queda en ~197.
            .frame(maxWidth: .infinity, minHeight: ExerciseVideo.minimumPlayer)
            .overlay {
                if !accepted {
                    ViewThatFits(in: .vertical) {
                        consent(video).fixedSize(horizontal: false, vertical: true)
                        ScrollView { consent(video) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CenitFill())
                } else if unavailable {
                    ViewThatFits(in: .vertical) {
                        recovery(video).fixedSize(horizontal: false, vertical: true)
                        ScrollView { recovery(video) }
                    }
                } else if playing == video.id, started == video.id || !card {
                    ExerciseVideoPlayer(video: video) { skip(video) }
                        // Uno nuevo por video: al saltar al siguiente, el reproductor se arma de cero.
                        .id(video.id)
                        .accessibilityLabel(Text("Video de técnica de \(video.channel.name)"))
                } else {
                    Button { playing = video.id } label: {
                        // El crédito del canal va chico en la esquina de la miniatura, no entre el video y el nombre.
                        thumbnail(video).overlay(alignment: card ? .bottomLeading : .center) {
                            if card {
                                ViewThatFits(in: .horizontal) {
                                    cardPlay.dynamicTypeSize(...DynamicTypeSize.xxxLarge).fixedSize()
                                    playBadge.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                }
                                .padding(CenitSpacing.item)
                            } else {
                                playBadge
                            }
                        }
                    }
                    .buttonStyle(.cenitPress)
                    .accessibilityLabel(Text("Reproducir video de técnica de \(video.channel.name)"))
                    .accessibilityValue(Text(verbatim: name))
                }
            }
            .cenitClip(RoundedRectangle(cornerRadius: label == nil && !card ? CenitRadius.row : 0, style: .continuous))
    }

    /// La primera vez: qué pasa al ver un video y aceptar. Los enlaces van justo debajo (`YouTubeNotice`).
    private func consent(_ video: ExerciseVideo) -> some View {
        VStack(spacing: CenitSpacing.group) {
            if !typeSize.isAccessibilitySize { consentText.multilineTextAlignment(.center) }
            Button("Aceptar y ver") {
                accepted = true
                playing = video.id
                started = video.id
            }
            .buttonStyle(.cenitCapsule(.primary, size: .compact))
            .accessibilityIdentifier("ficha.aceptarVideos")
        }
        .frame(maxWidth: .infinity)
        .padding(CenitSpacing.group)
    }

    private var consentText: some View {
        Text("Los videos vienen de YouTube. Al verlos, Google recibe datos como tu dirección de internet y lo que ves.")
            .cenitText(.supporting)
    }

    private func recovery(_ video: ExerciseVideo) -> some View {
        VStack(spacing: CenitSpacing.item) {
            Text("No se pudo reproducir el video.").cenitText(.supporting)
            Button("Reintentar") {
                // Recuperar también las alternativas que se descartaron al perder la conexión.
                order = videos
                failed.removeAll()
                unavailable = false
                playing = videos.first?.id
            }
            .buttonStyle(.cenitCapsule(.secondary, size: .compact))
            Button("Abrir en YouTube") { openURL(video.url) }
                .buttonStyle(.cenitCapsule(.outline, size: .compact))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CenitSpacing.item)
    }

    /// El video no se pudo (el dueño no deja insertarlo: 101, 150, 153; se borró, error o no cargó): sube y suena el
    /// siguiente que no haya fallado; si no queda ninguno, se ofrece reintentar o salir a YouTube.
    private func skip(_ video: ExerciseVideo) {
        guard playing == video.id else { return }
        failed.insert(video.id)
        if let next = ExerciseVideos.next(in: videos, failed: failed) {
            withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
                order = [next] + order.filter { $0.id != next.id && !failed.contains($0.id) }
                playing = next.id
            }
        } else {
            playing = nil
            unavailable = true
        }
    }

    /// Sube un video al lugar grande y lo reproduce (en el video, no en la animación).
    private func bring(_ video: ExerciseVideo) {
        unavailable = false
        failed.removeAll()
        withAnimation(CenitMotion.animation(CenitMotion.tick, reduceMotion: reduceMotion)) {
            order = [video] + order.filter { $0.id != video.id }
            page = 0
            playing = video.id
        }
    }

    private func card(_ video: ExerciseVideo) -> some View {
        FichaVideoCard(video: video, name: name) { bring(video) }
    }

    private func thumbnail(_ video: ExerciseVideo) -> some View { FichaVideoThumbnail(video: video) }

    /// El ▶ blanco y grande, con sombra, para que se vea sobre cualquier miniatura.
    private var cardPlay: some View {
        // Una pastilla «▶ Ver técnica» en la esquina, sobre vidrio oscuro: no tapa a la persona.
        Label { Text("Ver técnica") } icon: { Image(systemName: CenitSymbol.play) }
            .cenitFont(.meta, weight: .semibold)
            .foregroundStyle(CenitColor.onImageLabel)
            .padding(.horizontal, CenitSpacing.group)
            .frame(minHeight: CenitButtonHeight.filter)
            .background(.ultraThinMaterial.opacity(CenitAlpha.scrim), in: Capsule())
            .background(CenitColor.imageLabel, in: Capsule())
            .environment(\.colorScheme, .dark)
            .accessibilityHidden(true)
    }

    private var playBadge: some View {
        Image(systemName: CenitSymbol.play)
            .cenitIcon(.inButton)
            .foregroundStyle(CenitColor.onImageLabel)
            .frame(width: CenitButtonHeight.round, height: CenitButtonHeight.round)
            .background(CenitColor.imageLabel, in: Circle())
            .accessibilityHidden(true)
    }
}

/// La tarjeta chica de un video de apoyo: miniatura 16:9 y el canal. Al tocarla sube al lugar grande y se reproduce.
struct FichaVideoCard: View {
    let video: ExerciseVideo
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CenitSpacing.inline) {
                Color.clear
                    .aspectRatio(ExerciseVideo.aspect, contentMode: .fit)
                    .overlay { FichaVideoThumbnail(video: video) }
                    .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                Text(verbatim: video.channel.name).cenitFont(.meta)
                    .foregroundStyle(CenitColor.secondaryLabel)
                    .lineLimit(1)
                    .padding(.horizontal, CenitSpacing.inline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Reproducir video de técnica de \(video.channel.name)"))
        .accessibilityValue(Text(verbatim: name))
    }
}

/// Una miniatura de «Videos» en Técnica: 16:9 con ▶ chico, el canal debajo en una línea y, el que está arriba, con contorno
/// lila y «Viendo».
struct FichaVideoTile: View {
    let video: ExerciseVideo
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CenitSpacing.item) {
                Color.clear
                    .aspectRatio(ExerciseVideo.aspect, contentMode: .fit)
                    .overlay { FichaVideoThumbnail(video: video) }
                    .overlay(alignment: .bottomLeading) {
                        Image(systemName: CenitSymbol.play)
                            .cenitIcon(.chevron)
                            .foregroundStyle(CenitColor.onImageLabel)
                            .padding(CenitSpacing.item)
                            .background(CenitColor.imageLabel, in: Circle())
                            .padding(CenitSpacing.item)
                    }
                    .cenitClip(RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous))
                    .overlay {
                        if isCurrent {
                            RoundedRectangle(cornerRadius: CenitRadius.row, style: .continuous)
                                .strokeBorder(CenitColor.Progress.strong.color, lineWidth: CenitStroke.now)
                        }
                    }
                HStack(spacing: CenitSpacing.inline) {
                    Text(verbatim: video.channel.name)
                        .foregroundStyle(CenitColor.secondaryLabel)
                    if isCurrent {
                        Text("· Viendo").foregroundStyle(CenitColor.Progress.strong.color)
                    }
                }
                .cenitFont(.meta)
                .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cenitPress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Video de técnica de \(video.channel.name)"))
        .accessibilityValue(isCurrent ? Text("Arriba") : Text(verbatim: ""))
        .accessibilityHint(isCurrent ? Text(verbatim: "") : Text("Lo pone arriba y lo reproduce"))
    }
}

/// La miniatura de YouTube (hqdefault es 4:3 con franjas: al llenar 16:9 se recortan).
struct FichaVideoThumbnail: View {
    let video: ExerciseVideo
    @AppStorage(YouTubeTerms.acceptedKey) private var accepted = false
    var body: some View {
        Color.clear
            .overlay {
                // El cuadro del video; si no hay, la miniatura de YouTube. Sin aceptar, no se pide.
                AsyncImage(url: YouTubeTerms.cover(video.frameURL, accepted: accepted)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else if phase.error != nil {
                        AsyncImage(url: YouTubeTerms.cover(video.thumbnailURL, accepted: accepted)) { $0.resizable().scaledToFill() } placeholder: {
                            Rectangle().fill(CenitFill())
                        }
                    } else {
                        Rectangle().fill(CenitFill())
                    }
                }
            }
            .cenitClipped()
            .accessibilityHidden(true)
    }
}

/// Lo que YouTube pide junto a sus videos: que se usa YouTube, sus Términos y la privacidad de Google.
struct YouTubeNotice: View {
    var body: some View {
        Text("Videos de YouTube. Al verlos aceptas sus [Términos](https://www.youtube.com/t/terms) y la [privacidad de Google](http://www.google.com/policies/privacy).")
            .cenitText(.meta)
            .tint(CenitColor.label)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("ficha.avisoYouTube")
    }
}

/// El reproductor oficial de YouTube (IFrame API, `youtube-nocookie.com`) en un `WKWebView`: en línea, sin videos
/// relacionados de otros canales y con autoplay solo porque la persona ya tocó ▶. La app se identifica con `origin` y
/// con el Referer de su `baseURL`. Nada se pone encima; nunca se descarga ni se toma el stream.
struct ExerciseVideoPlayer: UIViewRepresentable {
    let video: ExerciseVideo
    /// El reproductor no pudo (error de YouTube o de red).
    var onError: () -> Void

    /// La identidad de la app ante YouTube: `https://` y el identificador de la app («https://com.cenit.app»).
    static var origin: String { "https://\((Bundle.main.bundleIdentifier ?? "com.cenit.app").lowercased())" }

    func makeCoordinator() -> Coordinator { Coordinator(onError: onError) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(WeakHandler(context.coordinator), name: Coordinator.channel)
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        #if DEBUG
        // El mismo mensaje que envía el reproductor si la fuente no se puede reproducir.
        if ProcessInfo.processInfo.arguments.contains("-cenitVideoError") {
            let page = "<script>setTimeout(() => window.webkit.messageHandlers.\(Coordinator.channel).postMessage({error:150}), 1200)</script>"
            web.loadHTMLString(page, baseURL: URL(string: Self.origin))
            return web
        }
        #endif
        web.loadHTMLString(Self.html(videoID: video.id, origin: Self.origin), baseURL: URL(string: Self.origin))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.onError = onError
    }

    /// Al salir de la pantalla o cambiar de video: se detiene.
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        coordinator.onError = {}
        web.pauseAllMediaPlayback()
        web.stopLoading()
        web.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.channel)
        web.loadHTMLString("", baseURL: nil)
    }

    /// La página con el reproductor. `onError` avisa a la app (101 y 150: el dueño no deja insertarlo; 153: sin
    /// identidad; 100: borrado o privado; cualquier otro, que la API no cargue en 12 s o que el video no esté listo 15 s
    /// después). La ficha salta entonces al siguiente video.
    static func html(videoID: String, origin: String) -> String {
        """
        <!DOCTYPE html>
        <html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <style>html,body{margin:0;padding:0;height:100%;background:#000;overflow:hidden}\
        #player{position:absolute;top:0;left:0;width:100%;height:100%}</style>
        </head><body>
        <div id="player"></div>
        <script>
        var ready = false, playerReady = false;
        function send(code) { window.webkit.messageHandlers.\(Coordinator.channel).postMessage({ error: code }); }
        function onYouTubeIframeAPIReady() {
          ready = true;
          setTimeout(function () { if (!playerReady) { send(-3); } }, 15000);
          new YT.Player('player', {
            host: 'https://www.youtube-nocookie.com',
            videoId: '\(videoID)',
            width: '100%', height: '100%',
            playerVars: { playsinline: 1, rel: 0, autoplay: 1, origin: '\(origin)' },
            events: {
              onReady: function (e) { playerReady = true; e.target.playVideo(); },
              onError: function (e) { send(e.data); }
            }
          });
        }
        setTimeout(function () { if (!ready) { send(-1); } }, 12000);
        </script>
        <script src="https://www.youtube.com/iframe_api" onerror="send(-2)"></script>
        </body></html>
        """
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        static let channel = "cenitVideo"
        var onError: () -> Void
        private var failed = false

        init(onError: @escaping () -> Void) { self.onError = onError }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            fail()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail(error) }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            fail(error)
        }

        /// La página propia y lo que pasa dentro del reproductor se queda; tocar el logo o el título de YouTube abre
        /// YouTube afuera.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
            let url = action.request.url
            let inFrame = action.targetFrame.map { !$0.isMainFrame } ?? false
            let own = url?.absoluteString == "about:blank" || url.map { "https://\($0.host ?? "")" == ExerciseVideoPlayer.origin } ?? true
            if inFrame || own {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
                if let url { UIApplication.shared.open(url) }
            }
        }

        /// Un enlace que pide ventana nueva (ver en YouTube): afuera.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url { UIApplication.shared.open(url) }
            return nil
        }

        /// Lo que la ficha misma cancela (salir, un enlace que se abre afuera) no es un error.
        private func fail(_ error: Error) {
            let error = error as NSError
            let cancelled = (error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled)
                || (error.domain == "WebKitErrorDomain" && error.code == 102)
            if !cancelled { fail() }
        }

        private func fail() {
            guard !failed else { return }
            failed = true
            Task { @MainActor in self.onError() } // fuera de la llamada de WebKit: quitar la vista ahí mismo la desarma
        }
    }

    /// `WKUserContentController` retiene a su manejador: así el coordinador no queda vivo para siempre.
    @MainActor private final class WeakHandler: NSObject, WKScriptMessageHandler {
        weak var target: WKScriptMessageHandler?
        init(_ target: WKScriptMessageHandler) { self.target = target }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            target?.userContentController(controller, didReceive: message)
        }
    }
}

/// Cuándo el nombre va encima del video (ataque a la ficha): solo si el nombre con su fundido deja ver la mitad de arriba
/// del video. Antes iba encima siempre y, con un nombre de dos renglones en el Duo cerrado, del video quedaba una franja
/// oscura.
enum FichaHeroLayout {
    /// Lo que el fundido sube por encima del nombre.
    static let fade: CGFloat = CenitSpacing.xxl  // diseño: libre — alto del fundido sobre el nombre
    /// Lo más del video que el nombre y su fundido pueden tapar.
    static let maxCover: CGFloat = 0.5

    static func nameOverVideo(label: CGFloat, video: CGFloat) -> Bool {
        guard label > 0, video > 0 else { return true }
        return label + fade <= video * maxCover
    }
}
