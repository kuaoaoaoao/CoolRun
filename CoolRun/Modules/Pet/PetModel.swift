import CoolRunCore
import Foundation
import SwiftUI

// MARK: - 心情

/// 她在想什么。比「忙 / 不忙」多几档，才看得出她在干活。
enum PetMood: Equatable, Sendable {
    case idle
    case thinking
    case working(String)
    case waiting
    case success
    case error
    case sleeping

    /// 呼吸与摇摆的周期（秒）。越急的档位晃得越快。
    nonisolated var breathPeriod: Double {
        switch self {
        case .idle: 2.4
        case .thinking: 1.6
        case .working: 2.0
        case .waiting: 0.9
        case .success: 1.5
        case .error: 3.2
        case .sleeping: 4.6
        }
    }

    nonisolated var swayPeriod: Double {
        switch self {
        case .idle: 3.1
        case .thinking: 1.8
        case .working: 2.2
        case .waiting: 1.1
        case .success: 1.6
        case .error: 4.0
        case .sleeping: 6.0
        }
    }

    /// 摇摆幅度（度）。
    nonisolated var swayDegrees: Double {
        switch self {
        case .idle: 1.5
        case .thinking: 2.2
        case .working: 1.8
        case .waiting: 3.0
        case .success: 2.6
        case .error: 1.0
        case .sleeping: 0.8
        }
    }

    /// 整体微微倾斜，用来区分「歪着头想」和「站直了等」。
    nonisolated var leanDegrees: Double {
        switch self {
        case .idle: 0
        case .thinking: -2.2
        case .working: -1.2
        case .waiting: 1.8
        case .success: 0
        case .error: 2.4
        case .sleeping: 3.0
        }
    }
}

// MARK: - 一次小动作

/// 手边没有骨骼，动作只能靠整只身体做：歪一下头、蹦一下、缩一下、转一圈。
///
/// 每个动作对应的关键帧在 `PetMotionLibrary` 里，这里只负责「叫什么、多久」。
enum PetAction: Equatable, Sendable {
    case none
    case lookLeft
    case lookRight
    case crouch
    case hop(CGFloat)
    /// 原地转一圈。
    case spin
    /// 向一侧冲（正数向右）。
    case dash(CGFloat)
    /// 扭一扭。
    case wiggle
    /// 伸懒腰。
    case stretch
    /// 抖一抖。
    case shake
    /// 蹦两下庆祝。
    case celebrate
    /// 瘫掉。
    case faint
    /// 打哈欠。
    case yawn
    /// 点头。
    case nod
    /// 探头。
    case peek

    nonisolated var duration: TimeInterval {
        switch self {
        case .none: 0
        case .lookLeft, .lookRight: 1.8
        case .crouch: 1.4
        case .hop: 0.62
        case .spin: 0.9
        case .dash: 0.78
        case .wiggle: 1.5
        case .stretch: 1.9
        case .shake: 0.7
        case .celebrate: 1.15
        case .faint: 2.6
        case .yawn: 1.7
        case .nod: 1.1
        case .peek: 2.2
        }
    }

    /// 这个动作对应哪段视频。没有对应素材的（比如只做了姿态变化的）返回 nil。
    nonisolated var clip: PetClip? {
        switch self {
        case .none: nil
        case .hop: .clickHappy
        case .lookLeft, .lookRight, .peek: .lookAround
        case .crouch: .clickShy
        case .spin: .clickHappy
        case .dash: .walkCrab
        case .wiggle: .clickTickle
        case .stretch: .stretch
        case .shake: .startled
        case .celebrate: .workCelebrate
        case .faint: .workTired
        case .yawn: .yawn
        case .nod: .clickShy
        }
    }

    /// 这个动作怎么画。`none` 没有。
    nonisolated var motion: PetMotion? {
        switch self {
        case .none: nil
        case .lookLeft: PetMotionLibrary.lookLeft
        case .lookRight: PetMotionLibrary.lookRight
        case .crouch: PetMotionLibrary.crouch
        case .hop(let height): PetMotionLibrary.hopMotion(height: height)
        case .spin: PetMotionLibrary.spin
        case .dash(let direction): PetMotionLibrary.dash(direction)
        case .wiggle: PetMotionLibrary.wiggle
        case .stretch: PetMotionLibrary.stretch
        case .shake: PetMotionLibrary.shake
        case .celebrate: PetMotionLibrary.celebrate
        case .faint: PetMotionLibrary.faint
        case .yawn: PetMotionLibrary.yawn
        case .nod: PetMotionLibrary.nod
        case .peek: PetMotionLibrary.peek
        }
    }

    /// 进度 0→1；`sin(πp)` 让动作自己回去，不用写回落逻辑。
    nonisolated func progress(at elapsed: TimeInterval) -> Double {
        guard duration > 0 else { return 0 }
        return min(max(elapsed / duration, 0), 1)
    }
}

// MARK: - 模型

/// 桌宠的表现状态：心情、气泡、压扁、空中姿态、正在做的小动作。
///
/// 窗口移动是 `PetController` 的事，这里只管「看起来怎么样」。
/// 所有动效都记时间戳、由视图按时钟算，不走 SwiftUI 的 `withAnimation`——
/// 视图那边是 `TimelineView` 逐帧重算的，隐式动画在那儿不生效。
@MainActor
@Observable
final class PetModel {
    static let shared = PetModel()

    /// 多久没动就睡着（秒）。
    nonisolated static let sleepAfter: TimeInterval = 240

    private(set) var mood: PetMood = .idle
    private(set) var bubble: String?
    private(set) var bubbleStartedAt = Date.distantPast

    /// 落地压扁的起点与力度。
    private(set) var squashStartedAt = Date.distantPast
    private(set) var squashStrength: CGFloat = 0

    /// 空中：影子要藏起来，身体顺着飞行方向倒。
    private(set) var airborne = false
    private(set) var flightLean: Double = 0

    private(set) var action: PetAction = .none
    private(set) var actionStartedAt = Date.distantPast

    private(set) var isSleeping = false

    /// 正在被搬着走（屏幕上溜达）。走的时候要满帧，不然看着像漂移。
    private(set) var isGliding = false

    /// 飘在头顶的小符号。视图按时钟画，这里只管生成和回收。
    private(set) var effects: [PetEffect] = []

    /// 现在该播哪个片段。视图拿它去换视频。
    ///
    /// 优先级：被拎着 > 一次性动作 > 心情底片。素材来自 `dsh-pet` 插件，
    /// 缺素材或者视频起不来的时候视图会退回立绘，这里照常算。
    private(set) var clip: PetClip = .idle

    /// 视频起不来（素材坏了 / 解码器不支持）时置 false，视图退回立绘。
    private(set) var videoAvailable = true

    /// 用户要不要用视频动作。关掉就走立绘合成，省一点电。
    var videoEnabled = true

    /// 气泡文案的语言。由 `WhalePetView` 在出现和切换语言时写入——
    /// 模型不直接读 `AppSettings.shared`，避免把全局状态带进表现层模型。
    var language: AppLanguage = .chinese

    /// 窗口藏起来时把视频也停掉——不然藏在屏幕外还在解码，白烧电。
    var videoPaused = false

    /// 素材在不在 bundle 里。只在启动时查一次——`frameInterval` 每秒要问好几次，
    /// 每次都去 `Bundle.main` 翻一遍不值得。
    private let clipsBundled = PetClip.idle.isBundled

    /// 这一刻画面是不是由视频层负责。
    var usesVideo: Bool {
        videoEnabled && videoAvailable && clipsBundled && clip.isBundled
    }

    /// 临时盖过心情的一次性片段（入睡、醒来这种不属于 `PetAction` 的）。
    private var clipOverride: PetClip?
    private var clipOverrideUntil = Date.distantPast

    /// 渲染时钟：视图读它触发重绘。
    ///
    /// 没用 `TimelineView(.periodic(by:))`——它的间隔只是「最早什么时候可以更新」，
    /// 视图一有变化 SwiftUI 照样按屏幕刷新率（这台 120Hz）重算；换成
    /// `.animation(minimumInterval:)` 更糟，它本来就跟着显示刷新率跑。
    /// 自己按 `frameInterval` 发 tick，才真的能把重绘压到 6fps，动作时升到 24fps。
    private(set) var frameTick = 0
    private(set) var frameTime = Date.timeIntervalSinceReferenceDate

    /// 关掉动效时停掉渲染时钟，画面定格（点击、拖动照常）。
    var animating = true

    private var renderTask: Task<Void, Never>?

    /// 「去那边逛逛」的请求：参数是往哪边、走多远（点）。由 `PetController` 搬窗口。
    @ObservationIgnored var onWander: ((CGFloat) -> Void)?

    /// 渲染帧率（秒/帧）。
    ///
    /// 菜单栏常驻程序不该为了一个装饰动画一直满帧重绘——那样即使什么都不做，
    /// 也会把 CPU 从睡眠里叫醒。所以按状态分档：睡着 3fps、待机 12fps、
    /// 在干活 20fps，只有真的飞起来或者正在做动作才用满帧 24fps。
    var frameInterval: TimeInterval {
        // 有视频在放的时候，画面本来就是视频层自己刷的，SwiftUI 这边只在
        // 气泡、特效需要动的时候才重算。实测这一条把待机 CPU 又压掉一半多。
        if usesVideo {
            if !effects.isEmpty { return 1.0 / 24.0 }
            if bubble != nil { return 1.0 / 8.0 }
            return 1.0
        }
        if isGliding { return 1.0 / 24.0 }
        if airborne { return 1.0 / 24.0 }
        if action != .none { return 1.0 / 24.0 }
        if isSleeping { return 1.0 / 2.0 }
        switch mood {
        case .sleeping:
            return 1.0 / 2.0
        case .thinking, .working, .waiting, .success, .error:
            return 1.0 / 15.0
        case .idle:
            // 呼吸一个周期四秒多，6fps 已经看不出顿；再快只是白烧电。
            return 1.0 / 6.0
        }
    }

    private var isDragging = false
    private var lastInteraction = Date()
    private var wasRunning = false
    private var transientMood: (mood: PetMood, until: Date)?
    private var bubbleToken = 0
    private var lastZzz = Date.distantPast
    private var loopTask: Task<Void, Never>?
    private var idleTask: Task<Void, Never>?

    private init() {}

    // MARK: 生命周期

    func start() {
        guard loopTask == nil else { return }
        loopTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.syncMood()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        renderTask?.cancel()
        renderTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.animating {
                    self.frameTime = Date.timeIntervalSinceReferenceDate
                    self.frameTick &+= 1
                    try? await Task.sleep(for: .seconds(self.frameInterval))
                } else {
                    // 定格时低频转一圈，别把任务停死，重新开动效要能立刻接上。
                    try? await Task.sleep(for: .seconds(0.5))
                }
            }
        }

        idleTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 9...22)))
                guard !Task.isCancelled, let self else { return }
                self.playIdleAction()
            }
        }
    }

    func stop() {
        loopTask?.cancel()
        idleTask?.cancel()
        renderTask?.cancel()
        loopTask = nil
        idleTask = nil
        renderTask = nil
    }

    // MARK: 外部事件

    /// 窗口正在被搬着走。只影响帧率。
    func setGliding(_ gliding: Bool) {
        guard gliding != isGliding else { return }
        isGliding = gliding
    }

    /// 冒一个小符号出来。
    func spawn(_ kind: PetEffectKind, count: Int = 1, at origin: CGPoint = CGPoint(x: 0.5, y: 0.3)) {
        effects.append(contentsOf: PetEffectBurst.make(kind, count: count, at: origin))
        if effects.count > 18 {
            effects.removeFirst(effects.count - 18)
        }
    }

    func setDragging(_ dragging: Bool) {
        isDragging = dragging
        lastInteraction = Date()
        if dragging {
            isSleeping = false
            action = .none
            clipOverride = nil
            clip = .drag
        } else {
            refreshClip()
        }
    }

    /// 被抛出去了：影子藏起来，身体顺着飞行方向倒一点。
    func setAirborne(_ flying: Bool, horizontalVelocity: CGFloat = 0) {
        airborne = flying
        flightLean = flying ? Double(max(-14, min(14, horizontalVelocity / 90))) : 0
    }

    /// 落地。strength 0~1，越大压得越扁。
    func land(strength: CGFloat) {
        squashStrength = max(0.2, min(1, strength))
        squashStartedAt = Date()
        if strength > 0.55 {
            spawn(.sweat, count: 2, at: CGPoint(x: 0.5, y: 0.36))
        }
    }

    /// 被戳了一下。
    func poke() {
        lastInteraction = Date()
        if isSleeping {
            isSleeping = false
            say(
                LocalizedString.l(
                    language,
                    en: "Mmm… I'm awake",
                    zh: "唔…醒了醒了",
                    ja: "ん…起きた起きた",
                    ko: "음… 일어났어"
                ),
                seconds: 2.2
            )
            playClip(.wake, seconds: 2.6)
        } else {
            let fallback = LocalizedString.l(
                language,
                en: "Huh?",
                zh: "嗯？",
                ja: "え？",
                ko: "응?"
            )
            say(Self.pokeLines(lang: language).randomElement() ?? fallback, seconds: 2.2)
        }
        spawn(.heart, count: 2, at: CGPoint(x: 0.5, y: 0.26))
        play(.hop(7))
    }

    /// 点气泡、双击之类的「正经事」也算互动。
    func touch() {
        lastInteraction = Date()
        isSleeping = false
    }

    /// 右键菜单里的「让她睡会儿」。
    func nap() {
        lastInteraction = Date().addingTimeInterval(Self.sleepAfter)
        isSleeping = true
        apply(.sleeping)
        playClip(.sleepStart, seconds: 3.2)
    }

    // MARK: 心情同步

    private func syncMood() {
        let coordinator = AgentCoordinator.shared
        let now = Date()

        pruneEffects(at: now)
        if isSleeping || mood == .sleeping, now.timeIntervalSince(lastZzz) > 1.9 {
            lastZzz = now
            spawn(.zzz, count: 1, at: CGPoint(x: 0.66, y: 0.24))
        }

        if coordinator.isRunning {
            wasRunning = true
            transientMood = nil
            if coordinator.pendingApproval != nil {
                apply(.waiting)
            } else if let last = coordinator.activities.last, !last.isFinished {
                apply(.working(Self.friendlyTool(last.name, lang: language)))
            } else {
                apply(.thinking)
            }
            return
        }

        if wasRunning {
            wasRunning = false
            let failed = !(coordinator.errorMessage ?? "").isEmpty
            let mood: PetMood = failed ? .error : .success
            transientMood = (mood, now.addingTimeInterval(failed ? 4 : 2.6))
            apply(mood)
            return
        }

        if let transient = transientMood, now < transient.until {
            apply(transient.mood)
            return
        }
        transientMood = nil

        if !isSleeping, now.timeIntervalSince(lastInteraction) > Self.sleepAfter {
            isSleeping = true
        }
        apply(isSleeping ? .sleeping : .idle)
    }

    private func apply(_ next: PetMood) {
        guard next != mood else { return }
        mood = next
        say(Self.bubbleText(for: next, lang: language), seconds: nil)
        react(to: next)
    }

    /// 换心情时顺手给个动作和小符号，别只是换张脸。
    private func react(to mood: PetMood) {
        switch mood {
        case .success:
            play(.celebrate)
            spawn(.sparkle, count: 4, at: CGPoint(x: 0.5, y: 0.3))
        case .error:
            play(.faint)
            spawn(.anger, count: 2, at: CGPoint(x: 0.5, y: 0.24))
        case .waiting:
            spawn(.question, count: 1, at: CGPoint(x: 0.72, y: 0.22))
        case .thinking:
            spawn(.note, count: 1, at: CGPoint(x: 0.28, y: 0.24))
        case .working:
            spawn(.sparkle, count: 1, at: CGPoint(x: 0.3, y: 0.3))
        case .sleeping:
            spawn(.zzz, count: 1, at: CGPoint(x: 0.66, y: 0.24))
        case .idle:
            break
        }
    }

    @ObservationIgnored private var lastSystemEmpathyAt = Date.distantPast

    /// 轻度响应本机高负载/高温：带 15 分钟冷却，不打扰工作，只偶发冒汗提醒。
    func reactToSystemLoad(cpuUsage: Double, cpuTemp: Double?) {
        guard mood == .idle, !isSleeping, !isDragging, bubble == nil else { return }
        let now = Date()
        guard now.timeIntervalSince(lastSystemEmpathyAt) >= 900 else { return }
        let isHot = (cpuTemp ?? 0) >= 88
        let isBusy = cpuUsage >= 0.85
        guard isHot || isBusy else { return }

        lastSystemEmpathyAt = now
        play(.shake)
        spawn(.sweat, count: 2, at: CGPoint(x: 0.72, y: 0.24))
        let lang = AppSettings.shared.language
        let line = isHot
            ? LocalizedString.l(lang, en: "Mac feels warm… want to check monitor?", zh: "电脑有点热呢，要看看监控吗？", ja: "少し熱いかも…モニターを見ますか？", ko: "Mac이 조금 뜨거워요… 모니터를 볼까요?")
            : LocalizedString.l(lang, en: "Fans are working hard…", zh: "风扇有点忙呢，看看是谁在跑？", ja: "CPU が少し忙しそうです…", ko: "CPU가 꽤 바빠 보여요…")
        say(line, seconds: 4.5)
    }

    private func say(_ text: String?, seconds: Double?) {
        bubbleToken += 1
        let token = bubbleToken
        bubble = text
        bubbleStartedAt = Date()
        guard let seconds else { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, token == self.bubbleToken else { return }
            self.bubble = nil
        }
    }

    // MARK: 空闲小动作

    /// 没人管的时候自己找点事做。
    ///
    /// 权重是调出来的：左右看、扭一扭这类小动作占大头（安静），
    /// 溜达、转圈这类大动作占小头（不然一直在动，吵）。
    private func playIdleAction() {
        guard mood == .idle, !isDragging, !isSleeping, !airborne, !isGliding, action == .none else { return }

        // 深夜（23:00–05:00）多打点哈欠，增加昼夜陪伴感
        let hour = Calendar.current.component(.hour, from: Date())
        if (hour >= 23 || hour < 5), Int.random(in: 0..<100) < 28 {
            play(.yawn)
            return
        }

        switch Int.random(in: 0..<100) {
        case ..<16: play(.lookLeft)
        case ..<32: play(.lookRight)
        case ..<42: play(.hop(9))
        case ..<50: play(.crouch)
        case ..<58: play(.wiggle)
        case ..<66: play(.stretch)
        case ..<72: play(.nod)
        case ..<77: play(.peek)
        case ..<82: play(.yawn)
        case ..<86: play(.spin)
        case ..<91: wander()
        case ..<95: playSpecialClip()
        default: play(.dash(CGFloat.random(in: -1...1)))
        }
    }

    /// 抽一段「有内容」的片段：应景的时节动画、吃东西、或者自己玩。
    ///
    /// 这类片段都是 10 秒的一次性动作，比点头歪头长得多，所以权重压得很低
    /// （只在 5% 的空闲抽签里出现），不然她会一直忙着吃。
    private func playSpecialClip() {
        let seasonal = PetClip.seasonal(for: Date())
        let roll = Int.random(in: 0..<10)
        let clip: PetClip?
        if let seasonal, roll < 4 {
            clip = seasonal
        } else if roll < 7 {
            clip = PetClip.eatClips.randomElement()
        } else {
            clip = PetClip.playClips.randomElement()
        }
        guard let clip, clip.isBundled else { return }
        playClip(clip, seconds: PetClip.typicalDuration)
    }

    /// 在屏幕上溜达一段：动作交给窗口，身体顺带做个前冲。
    private func wander() {
        guard let onWander else { return }
        let direction: CGFloat = Bool.random() ? 1 : -1
        play(.dash(direction))
        onWander(direction * CGFloat.random(in: 60...180))
    }

    private func pruneEffects(at now: Date) {
        guard !effects.isEmpty else { return }
        effects.removeAll { !$0.isAlive(at: now) }
    }

    /// 当前动作的姿态。视图和模型用同一个时钟，掉帧只是跳一下，不会跑偏。
    func actionPose(at time: TimeInterval) -> PetPose {
        guard let motion = action.motion else { return .rest }
        return motion.pose(elapsed: time - actionStartedAt.timeIntervalSinceReferenceDate)
    }

    private func play(_ next: PetAction) {
        guard next != .none else { return }
        action = next
        actionStartedAt = Date()
        refreshClip()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(next.duration))
            guard let self, self.action == next else { return }
            self.action = .none
            self.refreshClip()
        }
    }

    // MARK: 片段

    /// 临时播一个不属于 `PetAction` 的一次性片段（入睡、醒来）。
    private func playClip(_ next: PetClip, seconds: TimeInterval) {
        clipOverride = next
        clipOverrideUntil = Date().addingTimeInterval(seconds)
        refreshClip()
    }

    /// 一次性片段播完了：收掉动作和临时片段，回到心情底片。
    func clipDidFinish() {
        if clipOverride == clip {
            clipOverride = nil
            clipOverrideUntil = .distantPast
        }
        if action != .none, action.duration > 0.4 {
            action = .none
        }
        refreshClip()
    }

    #if DEBUG
    /// 调试用：测试之间复位「视频可用」标志。
    func debugResetVideoAvailability() { videoAvailable = true }

    /// 调试用：无视状态直接播某段。
    func debugPlayClip(_ next: PetClip, seconds: TimeInterval) {
        clipOverride = next
        clipOverrideUntil = Date().addingTimeInterval(seconds)
        refreshClip()
    }
    #endif

    /// 视频起不来，退回立绘。
    func markVideoUnavailable() {
        guard videoAvailable else { return }
        videoAvailable = false
    }

    /// 按「被拎着 > 临时片段 > 动作 > 心情」重新算该播什么。
    private func refreshClip() {
        guard videoAvailable else { return }
        let next: PetClip
        if isDragging {
            next = .drag
        } else if let override = clipOverride, Date() < clipOverrideUntil {
            next = override
        } else if let actionClip = action.clip {
            next = actionClip
        } else {
            next = Self.baseClip(for: mood)
        }
        if clip != next { clip = next }
    }

    /// 每个心情的「底片」——没有动作时就一直循环这个。
    nonisolated static func baseClip(for mood: PetMood) -> PetClip {
        switch mood {
        case .idle: .idle
        case .thinking: .thinking
        case .working: .workBusy
        case .waiting: .workPace
        // 庆祝是一次性的（由 `react(to:)` 放），底片还是接着干活——
        // 底片必须是循环片段，否则一次性片段播完就定格在那里。
        case .success: .workBusy
        case .error: .workTired
        case .sleeping: .sleepLoop
        }
    }

    // MARK: 文案

    nonisolated static func bubbleText(for mood: PetMood, lang: AppLanguage) -> String? {
        switch mood {
        case .idle: nil
        case .sleeping: "z Z"
        case .thinking:
            LocalizedString.l(lang, en: "Thinking…", zh: "本鱼在想…", ja: "考え中…", ko: "생각 중…")
        case .working(let tool):
            LocalizedString.l(
                lang,
                en: "Using \(tool)",
                zh: "在用「\(tool)」",
                ja: "「\(tool)」を使ってる",
                ko: "\(tool) 사용 중"
            )
        case .waiting:
            LocalizedString.l(
                lang,
                en: "Waiting for your tap~",
                zh: "等你点一下下～",
                ja: "タップ待ってるよ～",
                ko: "한 번만 눌러 줘~"
            )
        case .success:
            LocalizedString.l(lang, en: "All done!", zh: "想好啦！", ja: "できたよ！", ko: "다 됐어!")
        case .error:
            LocalizedString.l(lang, en: "Oops, got stuck", zh: "哎呀，卡住了", ja: "あら、詰まっちゃった", ko: "어라, 막혔어")
        }
    }

    /// 工具名太长，气泡里放不下，翻成人话。
    nonisolated static func friendlyTool(_ name: String, lang: AppLanguage) -> String {
        switch name {
        case "system_snapshot":
            LocalizedString.l(lang, en: "Checking system", zh: "看系统", ja: "システム確認", ko: "시스템 확인")
        case "system_processes":
            LocalizedString.l(lang, en: "Reading processes", zh: "翻进程", ja: "プロセス確認", ko: "프로세스 확인")
        case "system_battery":
            LocalizedString.l(lang, en: "Checking battery", zh: "看电池", ja: "バッテリー確認", ko: "배터리 확인")
        case "system_network":
            LocalizedString.l(lang, en: "Checking network", zh: "看网速", ja: "ネット速度確認", ko: "네트워크 확인")
        case "gold_price":
            LocalizedString.l(lang, en: "Gold price", zh: "查金价", ja: "金価格を確認", ko: "금 시세 확인")
        case "gold_history":
            LocalizedString.l(lang, en: "Gold history", zh: "翻金价历史", ja: "金価格履歴", ko: "금 시세 기록")
        case "gold_signals", "gold_technical":
            LocalizedString.l(lang, en: "Crunching indicators", zh: "算指标", ja: "指標を計算", ko: "지표 계산")
        case "gold_forecast", "gold_strategy":
            LocalizedString.l(lang, en: "Planning strategy", zh: "想策略", ja: "戦略を検討", ko: "전략 구상")
        case "calendar_upcoming":
            LocalizedString.l(lang, en: "Checking calendar", zh: "翻日程", ja: "予定を確認", ko: "일정 확인")
        case "english_daily":
            LocalizedString.l(lang, en: "Today's English", zh: "备今日英语", ja: "今日の英語を準備", ko: "오늘의 영어 준비")
        case "notes_search":
            LocalizedString.l(lang, en: "Searching notes", zh: "翻笔记", ja: "メモを検索", ko: "메모 검색")
        case "notes_create":
            LocalizedString.l(lang, en: "Writing a note", zh: "记笔记", ja: "メモを作成", ko: "메모 작성")
        case "notes_toggle_pin":
            LocalizedString.l(lang, en: "Pinning a note", zh: "钉笔记", ja: "メモを固定", ko: "메모 고정")
        case "clipboard_search":
            LocalizedString.l(lang, en: "Searching clipboard", zh: "翻剪贴板", ja: "クリップボード検索", ko: "클립보드 검색")
        case "clipboard_copy":
            LocalizedString.l(lang, en: "Copying", zh: "复制", ja: "コピー", ko: "복사")
        case "ui_switch_panel":
            LocalizedString.l(lang, en: "Switching panel", zh: "换面板", ja: "パネル切替", ko: "패널 전환")
        case "notify":
            LocalizedString.l(lang, en: "Notifying you", zh: "提醒你", ja: "通知する", ko: "알려 주기")
        case "reminder_create":
            LocalizedString.l(lang, en: "Setting a reminder", zh: "设提醒", ja: "リマインダー作成", ko: "알림 설정")
        case "screenshot":
            LocalizedString.l(lang, en: "Screenshot", zh: "截图", ja: "スクリーンショット", ko: "스크린샷")
        default:
            name.hasPrefix("plugin_")
                ? LocalizedString.l(lang, en: "Running a plugin", zh: "用插件", ja: "プラグイン使用", ko: "플러그인 사용")
                : name
        }
    }

    nonisolated static func pokeLines(lang: AppLanguage) -> [String] {
        [
            LocalizedString.l(lang, en: "Huh?", zh: "诶？", ja: "え？", ko: "응?"),
            LocalizedString.l(lang, en: "Slacking off…", zh: "摸鱼中…", ja: "サボり中…", ko: "딩굴 중…"),
            LocalizedString.l(lang, en: "What now~", zh: "干嘛呀～", ja: "なあに～", ko: "뭐야~"),
            LocalizedString.l(lang, en: "I'm here", zh: "本鱼在呢", ja: "ここにいるよ", ko: "여기 있어"),
            LocalizedString.l(
                lang,
                en: "Got business? Otherwise I'm slacking",
                zh: "有事说事，没事摸鱼",
                ja: "用があるなら言って、なければサボる",
                ko: "볼일 있으면 말해, 없으면 딩굴"
            ),
            LocalizedString.l(lang, en: "Stop poking, it tickles", zh: "别戳啦，痒", ja: "つつかないで、くすぐったい", ko: "찌르지 마, 간지러워"),
            LocalizedString.l(
                lang,
                en: "Poke again and it's a paid service",
                zh: "再戳就要收费了",
                ja: "もうつついたら有料だよ",
                ko: "더 찌르면 유료야"
            ),
        ]
    }
}
