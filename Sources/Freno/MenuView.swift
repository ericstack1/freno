import FrenoCore
import SwiftUI

/// The garden in the menu bar, its settings, and the reason before loosening a limit.
struct MenuView: View {
    @ObservedObject var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var still

    static let size = CGSize(width: 380, height: 620)
    /// Below the garden: the week and the buttons, so nothing covers the stems.
    private static let foot: CGFloat = 84

    private var rule: Rule? { model.engine.featured(model.now) }
    private var paused: Bool { model.engine.isPaused(model.now) }

    var body: some View {
        ZStack {
            switch model.page {
            case .home: home.transition(.opacity)
            case .settings: settings.transition(.opacity)
            case .friction: friction.transition(.opacity)
            case .permission: permission.transition(.opacity)
            case .store: store.transition(.opacity)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            ZStack {
                GardenView(scene: .menu, flowers: model.flowers(rule), soft: true).overlay(Ink.shade.opacity(0.6))
                if model.page == .home || model.page == .store {
                    GardenView(scene: .menu, flowers: model.flowers(rule), look: look, blink: model.blinks, bed: model.open(rule), dress: model.page == .store ? model.dressTrying : model.dress, onPoke: model.poke)
                        .mask { LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
                        .padding(.bottom, Self.foot)
                }
            }
                .ignoresSafeArea()
        }
        .animation(still ? nil : .easeOut(duration: 0.16), value: model.page)
        .environment(\.colorScheme, .dark)
    }

    /// The bird glances around, and stares at you when little is left.
    private var look: CGSize {
        if model.flowers(rule) < 4 { return CGSize(width: -0.8, height: 0.3) }
        return Int(model.now.timeIntervalSinceReferenceDate) / 7 % 2 == 0 ? CGSize(width: 0.5, height: -0.6) : CGSize(width: -0.6, height: -0.1)
    }

    // MARK: Home

    private var home: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(title).serif(title.count > 8 ? 46 : 52).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                Button { model.page = .store } label: { purse(hat: true) }.buttonStyle(.plain).spot(60)
                    .help(t("Tienda de gorros", "Hat store")).accessibilityLabel(t("Tienda de gorros, \(model.engine.saved) flores", "Hat store, \(model.engine.saved) flowers"))
            }
            Logo.text(subtitle, rule, 14).sans(15).foregroundStyle(.white).lineLimit(1).truncationMode(.middle)
            if let notice {
                Button(notice) { model.page = .settings }.buttonStyle(PillButton(height: 34)).padding(.top, 12)
            }
            Spacer()
            if !model.engine.state.rules.isEmpty { WeekRow(days: model.engine.week(model.now)).id(model.openings).padding(.bottom, 12) }
            HStack(spacing: 8) {
                if model.visit != nil, !paused {
                    Button(t("Ya terminé", "I'm done")) { model.finish() }.buttonStyle(PillButton(kind: .dark)).spot(61)
                } else if paused {
                    Button(t("Reanudar", "Resume")) { model.request(.resume) }.buttonStyle(PillButton(kind: .dark))
                } else {
                    Menu(t("Pausar", "Pause")) {
                        Button(t("15 minutos", "15 minutes")) { model.request(.pause(.quarter)) }
                        Button(t("1 hora", "1 hour")) { model.request(.pause(.hour)) }
                        Button(t("Hasta mañana", "Until tomorrow")) { model.request(.pause(.untilTomorrow)) }
                    }
                    .menuStyle(.button).buttonStyle(PillButton(kind: .dark)).menuIndicator(.hidden).fixedSize()
                }
                Spacer()
                Button(t("Salir de Freno", "Quit Freno")) { model.quit() }.buttonStyle(PillButton(kind: .plain)).help("⌘Q")
                Button { model.page = .settings } label: { Image(systemName: "gearshape").font(.system(size: 17, weight: .medium)).frame(width: 24) }
                    .buttonStyle(PillButton()).help(t("Ajustes", "Settings")).accessibilityLabel(t("Ajustes", "Settings"))
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.top, 20).padding(.bottom, 16)
    }

    // MARK: The store

    /// The flowers kept so far.
    private func purse(hat: Bool) -> some View {
        HStack(spacing: 5) {
            if hat, let image = Garden.hat(model.engine.hat ?? .paja) { Painting(image: image).frame(width: 32, height: 24) }
            if let flower = Garden.piece("flor-marg-dia") { Painting(image: flower).frame(width: 22, height: 22) }
            Text("\(model.engine.saved)").sans(14).foregroundStyle(.white).monospacedDigit()
        }
        .padding(.horizontal, 12).frame(height: 36)
        .background(Capsule().fill(Ink.shade.opacity(0.5)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1))
        .contentShape(Capsule())
    }

    /// The garden stays behind, so each hat is seen on the bird.
    private var store: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                icon("chevron.left", t("Volver", "Back")) { model.page = .home }
                Text(t("Gorros", "Hats")).serif(28).foregroundStyle(.white)
                Spacer()
                purse(hat: false).accessibilityElement(children: .ignore).accessibilityLabel(t("Tienes \(model.engine.saved) flores", "You have \(model.engine.saved) flowers"))
            }
            Spacer()
            VStack(spacing: 8) {
                ForEach([0, 3], id: \.self) { start in
                    HStack(spacing: 8) { ForEach(Hat.allCases[start..<start + 3], id: \.self) { shelf($0) } }
                }
                counter.frame(height: 44)
            }
            .padding(10)
            .background { RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Ink.shade.opacity(0.93)) }
            Button(t("Salir de Freno", "Quit Freno")) { model.quit() }.buttonStyle(PillButton(kind: .plain, height: 28))
        }
        .padding(.horizontal, 12).padding(.top, 16).padding(.bottom, 10)
    }

    private func shelf(_ hat: Hat) -> some View {
        let mine = model.engine.owns(hat), on = (model.trying ?? model.engine.hat) == hat
        return Button { model.pick(hat) } label: {
            VStack(spacing: 2) {
                if let image = Garden.hat(hat) { Painting(image: image).frame(width: 74, height: 56) }
                HStack(spacing: 3) {
                    if mine {
                        Image(systemName: on ? "checkmark.circle.fill" : "checkmark").font(.system(size: 11, weight: .bold))
                        Text(on ? t("Puesto", "On") : t("Tuyo", "Yours")).sans(12)
                    } else {
                        if let flower = Garden.piece("flor-marg-dia") { Painting(image: flower).frame(width: 16, height: 16) }
                        Text("\(hat.price)").sans(13)
                    }
                }
                .foregroundStyle(.white).frame(height: 18)
            }
            .frame(maxWidth: .infinity).frame(height: 86)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(on ? 0.26 : 0.1)))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? Ink.honey : .white.opacity(0.16), lineWidth: on ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hat.name + ", " + (mine ? on ? t("puesto", "on") : t("tuyo", "yours") : t("\(hat.price) flores", "\(hat.price) flowers")))
        .accessibilityAddTraits(on ? .isSelected : [])
        .spot(40 + Hat.allCases.firstIndex(of: hat)!)
    }

    @ViewBuilder private var counter: some View {
        if let hat = model.trying {
            let short = hat.price - model.engine.saved
            Button(short > 0 ? short == 1 ? t("Te falta 1 flor", "1 flower to go") : t("Te faltan \(short) flores", "\(short) flowers to go")
                             : t("Comprar por \(hat.price) flores", "Buy for \(hat.price) flowers")) { model.buy() }
                .buttonStyle(PillButton(wide: true)).disabled(short > 0).spot(50)
        } else {
            Text(t("Las flores que te quedan al final del día son para gastar aquí", "The flowers left at the end of each day are yours to spend here"))
                .sans(13).foregroundStyle(Ink.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var title: String {
        if paused { return t("En pausa", "Paused") }
        guard let rule else { return t("Sin límites", "No limits") }
        if let visit = model.visit { return "\(visit.petals) min" }
        return model.engine.isOverLimit(rule) ? t("Hasta mañana", "Until tomorrow") : "\(model.engine.minutesLeft(rule)) min"
    }

    private var subtitle: String {
        if paused, let until = model.engine.state.pause?.until { return { (hour: String) in t("Freno vuelve a las \(hour)", "Freno is back at \(hour)") }(until.formatted(.dateTime.hour().minute().locale(Language.locale))) }
        guard let rule else { return t("Agrega un sitio en Ajustes", "Add a site in Settings") }
        if model.visit != nil { return t("más en \(Logo.slot). Lo que no uses vuelve a crecer", "left on \(Logo.slot). What you don't use grows back") }
        let flowers = model.flowers(rule), tomorrow = model.engine.tomorrow(rule)
        if flowers == 0 { return tomorrow < 10 ? t("Mañana abre con \(tomorrow) flores", "Tomorrow opens with \(tomorrow) flowers") : t("El jardín abre a medianoche", "The garden opens at midnight") }
        return t("\(flowers) de 10 flores para \(Logo.slot)", "\(flowers) of 10 flowers for \(Logo.slot)")
    }

    /// Something that keeps Freno from working.
    private var notice: String? {
        if let id = model.denied.min() { return { (name: String) in t("Freno no puede ver \(name)", "Freno can't see \(name)") }(Browser.with(id)?.name ?? t("el navegador", "the browser")) }
        return model.engine.state.browsers.isEmpty && model.engine.state.rules.contains { $0.kind == .site } ? t("Elige tu navegador", "Choose your browser") : nil
    }

    // MARK: Settings

    private var settings: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Button { model.backHome() } label: { Image(systemName: "chevron.left").font(.system(size: 15, weight: .medium)).frame(width: 32, height: 32).contentShape(Rectangle()) }
                    .buttonStyle(.plain).foregroundStyle(.white).accessibilityLabel(t("Volver", "Back"))
                Text(t("Ajustes", "Settings")).serif(28).foregroundStyle(.white)
                Spacer()
                languages.padding(.trailing, 16)
            }
            .padding(.leading, 8).padding(.top, 14).padding(.bottom, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(model.denied.sorted(), id: \.self) { deniedBanner(Browser.with($0)?.name ?? $0) }
                    limits
                    browsers
                    VStack(alignment: .leading, spacing: 4) {
                        GardenSwitch(label: t("Flores al entrar", "Flowers on the way in"), on: model.showsBurst) { model.setBurst($0) }
                        GardenSwitch(label: t("Abrir al iniciar sesión", "Open at login"), on: model.opensAtLogin) { model.setOpensAtLogin($0) }
                        if let error = model.loginError { note(error, Ink.petal) }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6).pane()
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button(t("Salir de Freno", "Quit Freno")) { model.quit() }.buttonStyle(PillButton(wide: true)).help("⌘Q")
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 16)
        }
    }

    private var languages: some View {
        HStack(spacing: 0) {
            ForEach([false, true], id: \.self) { english in
                let on = model.isEnglish == english
                Button { model.setEnglish(english) } label: {
                    Text(english ? "English" : "Español").sans(12).foregroundStyle(on ? Ink.dark : .white)
                        .padding(.horizontal, 12).frame(height: 28)
                        .background { if on { Capsule().fill(.white.opacity(0.92)) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(Ink.shade.opacity(0.38)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
    }

    private var limits: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.engine.state.rules.isEmpty { note(t("No hay nada limitado. Agrega un sitio.", "Nothing is limited. Add a site."), Ink.soft) }
            ForEach(model.engine.state.rules) { row($0) }
            HStack(spacing: 8) {
                GardenField(placeholder: t("Agregar sitio", "Add a site"), text: $model.newSite, height: 34, onSubmit: model.addSite)
                Button(t("Agregar", "Add")) { model.addSite() }.buttonStyle(PillButton(height: 34)).disabled(model.newSite.isEmpty)
            }
            if let error = model.siteError { note(error, Ink.petal) }
            Menu(t("Limitar una app abierta", "Limit an open app")) {
                ForEach(model.candidates, id: \.id) { app in Button(app.name) { model.addApp(app.id, app.name) } }
            }
            .menuStyle(.button).buttonStyle(PillButton(kind: .plain, height: 28)).menuIndicator(.hidden).fixedSize()
        }
        .padding(14).pane()
    }

    private func row(_ rule: Rule) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                let face = Logo.image(rule, 30)
                if let face { Image(nsImage: face).padding(.trailing, 10).help(rule.name).accessibilityLabel(rule.name) }
                VStack(alignment: .leading, spacing: 0) {
                    if face == nil { Text(rule.name).serif(16).foregroundStyle(.white).lineLimit(1).truncationMode(.middle) }
                    Text(status(rule)).sans(12).foregroundStyle(model.engine.isOverLimit(rule) ? Ink.honey : Ink.soft)
                }
                Spacer(minLength: 4)
                icon("minus", t("Bajar el tope de \(rule.name)", "Lower the limit for \(rule.name)")) { model.request(.setLimit(ruleID: rule.id, minutes: rule.limitMinutes - 5)) }
                    .disabled(rule.limitMinutes <= 5)
                icon("plus", t("Subir el tope de \(rule.name)", "Raise the limit for \(rule.name)")) { model.request(.setLimit(ruleID: rule.id, minutes: rule.limitMinutes + 5)) }
                    .disabled(rule.limitMinutes >= 480)
                icon("trash", t("Quitar \(rule.name)", "Remove \(rule.name)")) { model.request(.remove(ruleID: rule.id)) }
            }
            FlowerRow(open: model.engine.flowers(rule))
        }
        .padding(.bottom, 6)
    }

    private func status(_ rule: Rule) -> String {
        if let pass = model.engine.pass(rule.id, model.now) {
            return t("Abierto \(Int(ceil(pass.until.timeIntervalSince(model.now) / 60))) min más", "Open for \(Int(ceil(pass.until.timeIntervalSince(model.now) / 60))) more min")
        }
        return t("\(Int(model.engine.usedSeconds(rule.id) / 60)) de \(rule.limitMinutes) min", "\(Int(model.engine.usedSeconds(rule.id) / 60)) of \(rule.limitMinutes) min")
    }

    private func icon(_ name: String, _ label: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: name).font(.system(size: 13, weight: .medium)).frame(width: 30, height: 30).contentShape(Rectangle()) }
            .buttonStyle(.plain).foregroundStyle(.white).help(label).accessibilityLabel(label)
    }

    private var browsers: some View {
        let on = model.engine.state.browsers
        return VStack(alignment: .leading, spacing: 2) {
            Text(t("Navegadores que Freno puede mirar", "Browsers Freno may look at")).sans(12).foregroundStyle(Ink.soft)
            ForEach(model.installed, id: \.bundleID) { b in
                GardenSwitch(label: b.name, on: on.contains(b.bundleID)) { model.setWatched(b, $0) }
            }
            if on.isEmpty { note(t("Activa solo el que uses. macOS te pedirá permiso para ese navegador.", "Turn on only the one you use. macOS will ask permission for that browser."), Ink.honey) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).pane()
    }

    private func deniedBanner(_ name: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t("Freno no puede ver \(name)", "Freno can't see \(name)")).serif(16).foregroundStyle(Ink.honey)
            note(t("Actívalo en Privacidad y seguridad › Automatización.", "Turn it on in Privacy & Security › Automation."), Ink.soft)
            Button(t("Abrir Ajustes del Sistema", "Open System Settings")) { model.openAutomationSettings() }.buttonStyle(PillButton(height: 34))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).pane()
    }

    private func note(_ text: String, _ color: Color) -> some View {
        Text(text).sans(12).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Permission

    /// Said before macOS asks, in plain words.
    private var permission: some View {
        let name = model.asking?.name ?? ""
        return VStack(alignment: .leading, spacing: 18) {
            Text(t("Freno y \(name)", "Freno and \(name)")).serif(34).foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 12) {
                point("checkmark", t("Lee la dirección de la pestaña al frente", "Reads the address of the tab in front"))
                point("checkmark", t("Cierra esa pestaña cuando tú lo pides", "Closes that tab when you ask"))
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16).pane()
            VStack(alignment: .leading, spacing: 12) {
                point("xmark", t("No lee lo que hay en las páginas", "Doesn't read what is on the pages"))
                point("xmark", t("No mira tu historial ni tus contraseñas", "Doesn't look at your history or passwords"))
                point("xmark", t("No guarda ni envía direcciones", "Doesn't save or send addresses"))
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16).pane()
            note(t("macOS te preguntará si Freno puede controlar \(name). Ese permiso es más amplio que lo que Freno usa, y puedes quitarlo cuando quieras.", "macOS will ask if Freno may control \(name). That permission is broader than what Freno uses, and you can take it back at any time."), Ink.soft)
            Spacer()
            HStack(spacing: 8) {
                Button(t("Ahora no", "Not now")) { model.answerPermission(false) }.buttonStyle(PillButton(wide: true))
                Button(t("Continuar", "Continue")) { model.answerPermission(true) }.buttonStyle(PillButton(kind: .dark, wide: true))
            }
            Button(t("Salir de Freno", "Quit Freno")) { model.quit() }.buttonStyle(PillButton(kind: .plain, height: 28)).frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 14)
    }

    private func point(_ sign: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: sign).font(.system(size: 12, weight: .bold)).foregroundStyle(sign == "xmark" ? Ink.petal : Ink.honey).frame(width: 14).accessibilityHidden(true)
            Text(text).sans(14).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Friction

    private var friction: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(question).serif(26).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            if case .setLimit(let id, let minutes)? = model.draft {
                let floor = (model.engine.rule(id)?.limitMinutes ?? 5) + 5
                HStack(spacing: 0) {
                    Text(t("Nuevo tope: \(minutes) min", "New limit: \(minutes) min")).sans(14).foregroundStyle(.white)
                    Spacer()
                    icon("minus", t("Menos minutos", "Fewer minutes")) { model.draft = .setLimit(ruleID: id, minutes: minutes - 5) }.disabled(minutes <= floor)
                    icon("plus", t("Más minutos", "More minutes")) { model.draft = .setLimit(ruleID: id, minutes: minutes + 5) }.disabled(minutes >= 480)
                }
            }
            GardenField(placeholder: t("¿Por qué?", "Why?"), text: $model.draftReason)
            note(t("Escribe al menos \(Engine.minimumReason) caracteres.", "Write at least \(Engine.minimumReason) characters."), Ink.soft)
            Spacer()
            HStack(spacing: 8) {
                Button(t("Mejor no", "Never mind")) { model.closeDraft() }.buttonStyle(PillButton(kind: .dark, wide: true))
                Button(t("Confirmar", "Confirm")) { model.confirmDraft() }.buttonStyle(PillButton(wide: true)).disabled(!model.canConfirm)
            }
            Button(t("Salir de Freno", "Quit Freno")) { model.quit() }.buttonStyle(PillButton(kind: .plain, height: 28)).frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 14)
    }

    private func name(_ id: String) -> String { model.engine.rule(id)?.name ?? id }

    private var question: String {
        switch model.draft {
        case .pause(.quarter): t("¿Pausar Freno 15 minutos?", "Pause Freno for 15 minutes?")
        case .pause(.hour): t("¿Pausar Freno 1 hora?", "Pause Freno for 1 hour?")
        case .pause(.untilTomorrow): t("¿Pausar Freno hasta mañana?", "Pause Freno until tomorrow?")
        case .remove(let id): t("¿Dejar de limitar \(name(id))?", "Stop limiting \(name(id))?")
        case .setLimit(let id, _): t("¿Subir el tope de \(name(id))?", "Raise the limit for \(name(id))?")
        case .unwatch(let id): t("¿Dejar de mirar \(Browser.with(id)?.name ?? id)?", "Stop looking at \(Browser.with(id)?.name ?? id)?")
        default: ""
        }
    }
}

extension Hat {
    @MainActor var name: String {
        switch self {
        case .paja: t("Sombrero de paja", "Straw hat")
        case .barista: t("Gorra de barista", "Barista cap")
        case .bruja: t("Sombrero de bruja", "Witch hat")
        case .navidad: t("Gorro de Navidad", "Santa hat")
        case .loro: t("Penacho de loro", "Parrot crest")
        case .corona: t("Corona", "Crown")
        }
    }
}
