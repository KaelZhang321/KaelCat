import Foundation

struct WordItem: Codable, Equatable {
    let en: String
    let zh: String
    let phonetic: String
}

enum Vocab {
    static let bankNames: [String] = ["雅思核心", "日常口语", "职场英语"]
    static let dailyCountChoices: [Int] = [5, 10, 15, 20, 30]
    static let intervalChoices: [Int] = [0, 1, 2]
    /// Random gap ranges in seconds: 5–9 min, 10–18 min, 25–45 min.
    static let intervalRanges: [(Double, Double)] = [(300, 540), (600, 1080), (1500, 2700)]

    static func bank(_ index: Int) -> [WordItem] {
        switch index {
        case 1: return dailyBank
        case 2: return workBank
        default: return ieltsBank
        }
    }

    static func intervalRange(_ index: Int) -> (Double, Double) {
        intervalRanges[max(0, min(2, index))]
    }

    static func dayKey(for date: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(String(format: "%02d", c.month ?? 0))-\(String(format: "%02d", c.day ?? 0))"
    }

    static func hashSeed(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 {
            h ^= UInt64(b)
            h &*= 0x100000001b3
        }
        return h
    }

    /// Stable SplitMix64 generator for deterministic shuffles.
    struct SeededRNG {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        mutating func nextInt(_ upper: Int) -> Int {
            guard upper > 1 else { return 0 }
            return Int(next() % UInt64(upper))
        }
    }

    static func shuffled<T>(_ items: [T], seed: UInt64) -> [T] {
        var arr = items
        var rng = SeededRNG(state: seed)
        guard arr.count > 1 else { return arr }
        for i in stride(from: arr.count - 1, through: 1, by: -1) {
            let j = rng.nextInt(i + 1)
            arr.swapAt(i, j)
        }
        return arr
    }

    /// Today's pool: shuffling whole bank with (dayKey + bank) seed guarantees that changing daily count
    /// from 10 to 15 keeps the first 10 words intact and appends 5 new ones, and words never duplicate in a pool.
    static func dailyPool(bankIndex: Int, count: Int, dayKey: String) -> [WordItem] {
        let source = bank(bankIndex)
        let seed = hashSeed("\(dayKey)|\(bankIndex)")
        let mixed = shuffled(source, seed: seed)
        return Array(mixed.prefix(max(1, min(count, mixed.count))))
    }

    static func loadProgress(from url: URL) -> VocabProgress {
        guard let data = try? Data(contentsOf: url),
              let p = try? JSONDecoder().decode(VocabProgress.self, from: data) else { return VocabProgress() }
        return p
    }

    static func saveProgress(_ p: VocabProgress, to url: URL) {
        if let data = try? JSONEncoder().encode(p), let str = String(data: data, encoding: .utf8) {
            try? Roster.atomicWrite(file: url, text: str)
        }
    }

    /// Ensures state matches today's pool & bank & count; sets initial nextAt within 35s when freshly enabled.
    static func ensure(state: inout VocabProgress, bankIndex: Int, count: Int, dayKey: String, nowWall: TimeInterval) {
        if state.dayKey != dayKey {
            state.shownToday = 0
            state.cycleNumber = 0
        }
        if state.dayKey != dayKey || state.bankIndex != bankIndex || state.poolCount != count || (state.remaining.isEmpty && state.poolCount == 0) {
            state.dayKey = dayKey
            state.bankIndex = bankIndex
            state.poolCount = count
            state.cycleNumber = 0
            state.remaining = []
        }
        if state.nextAt == 0 {
            state.nextAt = nowWall + 30
        }
    }

    /// Picks the next word from the cyclic pool and schedules the next appearance at a random gap.
    static func nextWord(bankIndex: Int, count: Int, intervalIndex: Int, nowWall: TimeInterval, dayKey: String,
                         state: inout VocabProgress, unitRandom: () -> Double = { Double.random(in: 0..<1) }) -> (word: WordItem, pos: Int, total: Int) {
        let pool = dailyPool(bankIndex: bankIndex, count: count, dayKey: dayKey)
        ensure(state: &state, bankIndex: bankIndex, count: pool.count, dayKey: dayKey, nowWall: nowWall)
        state.dayKey = dayKey
        state.bankIndex = bankIndex
        state.poolCount = pool.count

        if state.remaining.isEmpty {
            state.cycleNumber += 1
            let order = shuffled(Array(0..<pool.count), seed: hashSeed("\(dayKey)|cycle|\(state.cycleNumber)|\(bankIndex)"))
            // Avoid repeating the same word back-to-back across cycle boundary.
            if order.count > 1, state.lastWordIndex >= 0, order.first == state.lastWordIndex {
                var mutable = order
                mutable.swapAt(0, 1)
                state.remaining = mutable
            } else {
                state.remaining = order
            }
        }
        let idx = state.remaining.removeFirst()
        state.lastWordIndex = idx
        state.shownToday += 1
        state.lastWord = pool[idx]
        let pos = pool.count - state.remaining.count
        state.lastPosition = pos

        let range = intervalRange(intervalIndex)
        let u = min(0.999999, max(0, unitRandom()))
        let gap = range.0 + (range.1 - range.0) * u
        state.nextAt = nowWall + gap
        return (pool[idx], pos, pool.count)
    }

    static let ieltsBank: [WordItem] = [
        WordItem(en: "perseverance", zh: "坚持不懈，毅力", phonetic: "/ˌpɜːsəˈvɪərəns/"),
        WordItem(en: "ambiguous", zh: "含糊不清的，有歧义的", phonetic: "/æmˈbɪɡjuəs/"),
        WordItem(en: "contemplate", zh: "深思熟虑，沉思", phonetic: "/ˈkɒntəmpleɪt/"),
        WordItem(en: "deteriorate", zh: "恶化，变坏", phonetic: "/dɪˈtɪəriəreɪt/"),
        WordItem(en: "elaborate", zh: "详细阐述，精心制作的", phonetic: "/ɪˈlæbərət/"),
        WordItem(en: "feasible", zh: "可行的，行得通的", phonetic: "/ˈfiːzəbl/"),
        WordItem(en: "genuine", zh: "真正的，真诚的", phonetic: "/ˈdʒenjuɪn/"),
        WordItem(en: "hypothesis", zh: "假设，假说", phonetic: "/haɪˈpɒθəsɪs/"),
        WordItem(en: "inevitable", zh: "不可避免的", phonetic: "/ɪnˈevɪtəbl/"),
        WordItem(en: "jeopardize", zh: "危及，损害", phonetic: "/ˈdʒepədaɪz/"),
        WordItem(en: "meticulous", zh: "一丝不苟的，缜密的", phonetic: "/məˈtɪkjələs/"),
        WordItem(en: "notorious", zh: "臭名昭著的", phonetic: "/nəʊˈtɔːriəs/"),
        WordItem(en: "obligation", zh: "义务，责任", phonetic: "/ˌɒblɪˈɡeɪʃn/"),
        WordItem(en: "pragmatic", zh: "务实的，讲究实效的", phonetic: "/præɡˈmætɪk/"),
        WordItem(en: "resilient", zh: "有韧性的，能快速恢复的", phonetic: "/rɪˈzɪliənt/"),
        WordItem(en: "scrutinize", zh: "仔细审查", phonetic: "/ˈskruːtənaɪz/"),
        WordItem(en: "tangible", zh: "有形的，切实可感的", phonetic: "/ˈtændʒəbl/"),
        WordItem(en: "unanimous", zh: "一致同意的", phonetic: "/juˈnænɪməs/"),
        WordItem(en: "versatile", zh: "多才多艺的，多用途的", phonetic: "/ˈvɜːsətaɪl/"),
        WordItem(en: "warrant", zh: "保证，使有必要", phonetic: "/ˈwɒrənt/"),
        WordItem(en: "accommodate", zh: "容纳，适应，提供住宿", phonetic: "/əˈkɒmədeɪt/"),
        WordItem(en: "beneficial", zh: "有益的，有利的", phonetic: "/ˌbenɪˈfɪʃl/"),
        WordItem(en: "coherent", zh: "连贯的，条理清楚的", phonetic: "/kəʊˈhɪərənt/"),
        WordItem(en: "deviate", zh: "偏离，背离", phonetic: "/ˈdiːvieɪt/"),
        WordItem(en: "enhance", zh: "提升，增强", phonetic: "/ɪnˈhɑːns/"),
        WordItem(en: "fluctuate", zh: "波动，起伏", phonetic: "/ˈflʌktʃueɪt/"),
        WordItem(en: "gratitude", zh: "感激，感谢", phonetic: "/ˈɡrætɪtjuːd/"),
        WordItem(en: "hierarchy", zh: "等级制度，层级", phonetic: "/ˈhaɪərɑːki/"),
        WordItem(en: "implicit", zh: "含蓄的，隐含的", phonetic: "/ɪmˈplɪsɪt/"),
        WordItem(en: "juxtapose", zh: "并置，把…放在一起对比", phonetic: "/ˌdʒʌkstəˈpəʊz/"),
        WordItem(en: "legitimate", zh: "合法的，正当合理的", phonetic: "/lɪˈdʒɪtəmət/"),
        WordItem(en: "magnitude", zh: "规模，巨大", phonetic: "/ˈmæɡnɪtjuːd/"),
        WordItem(en: "negligible", zh: "可忽略不计的", phonetic: "/ˈneɡlɪdʒəbl/"),
        WordItem(en: "objective", zh: "客观的；目标", phonetic: "/əbˈdʒektɪv/"),
        WordItem(en: "preliminary", zh: "初步的，预备的", phonetic: "/prɪˈlɪmɪnəri/"),
        WordItem(en: "redundant", zh: "多余的，冗余的", phonetic: "/rɪˈdʌndənt/"),
        WordItem(en: "substantial", zh: "大量的，实质性的", phonetic: "/səbˈstænʃl/"),
        WordItem(en: "transparent", zh: "透明的，公开清晰的", phonetic: "/trænsˈpærənt/"),
        WordItem(en: "ubiquitous", zh: "无处不在的", phonetic: "/juːˈbɪkwɪtəs/"),
        WordItem(en: "validity", zh: "有效性，正当性", phonetic: "/vəˈlɪdəti/"),
        WordItem(en: "withdraw", zh: "撤回，退出，取款", phonetic: "/wɪðˈdrɔː/"),
        WordItem(en: "allocate", zh: "分配，拨给", phonetic: "/ˈæləkeɪt/"),
        WordItem(en: "bias", zh: "偏见，偏心", phonetic: "/ˈbaɪəs/"),
        WordItem(en: "consensus", zh: "共识，一致看法", phonetic: "/kənˈsensəs/"),
        WordItem(en: "diligent", zh: "勤勉的，刻苦的", phonetic: "/ˈdɪlɪdʒənt/"),
        WordItem(en: "empirical", zh: "凭经验或实证的", phonetic: "/emˈpɪrɪkl/"),
        WordItem(en: "formidable", zh: "令人生畏的，艰巨的", phonetic: "/ˈfɔːmɪdəbl/"),
        WordItem(en: "vulnerable", zh: "脆弱的，易受伤害的", phonetic: "/ˈvʌlnərəbl/"),
        WordItem(en: "suppress", zh: "抑制，镇压", phonetic: "/səˈpres/"),
        WordItem(en: "momentum", zh: "势头，动力", phonetic: "/məˈmentəm/"),
        WordItem(en: "proficient", zh: "熟练的，精通的", phonetic: "/prəˈfɪʃnt/"),
        WordItem(en: "compelling", zh: "令人信服的，引人入胜的", phonetic: "/kəmˈpelɪŋ/"),
        WordItem(en: "lucid", zh: "清晰易懂的", phonetic: "/ˈluːsɪd/"),
        WordItem(en: "arbitrary", zh: "任意的，武断的", phonetic: "/ˈɑːbɪtrəri/"),
        WordItem(en: "conspicuous", zh: "显眼的，惹人注意的", phonetic: "/kənˈspɪkjuəs/"),
        WordItem(en: "diminish", zh: "减少，削弱", phonetic: "/dɪˈmɪnɪʃ/"),
        WordItem(en: "eloquent", zh: "雄辩的，口才流利的", phonetic: "/ˈeləkwənt/"),
        WordItem(en: "frugal", zh: "节俭的，朴素的", phonetic: "/ˈfruːɡl/"),
        WordItem(en: "hinder", zh: "阻碍，妨碍", phonetic: "/ˈhɪndə/"),
        WordItem(en: "immense", zh: "巨大的，极广大的", phonetic: "/ɪˈmens/"),
        WordItem(en: "intricate", zh: "复杂精细的", phonetic: "/ˈɪntrɪkət/"),
        WordItem(en: "levy", zh: "征收（税），征税", phonetic: "/ˈlevi/"),
        WordItem(en: "mitigate", zh: "减轻，缓解", phonetic: "/ˈmɪtɪɡeɪt/"),
        WordItem(en: "nuance", zh: "细微差别", phonetic: "/ˈnjuːɑːns/"),
        WordItem(en: "obsolete", zh: "过时的，淘汰的", phonetic: "/ˈɒbsəliːt/"),
        WordItem(en: "pervasive", zh: "普遍的，渗透的", phonetic: "/pəˈveɪsɪv/"),
        WordItem(en: "reconcile", zh: "调和，使和解", phonetic: "/ˈrekənsaɪl/"),
        WordItem(en: "scrupulous", zh: "极其严谨的，一丝不苟的", phonetic: "/ˈskruːpjələs/"),
        WordItem(en: "trivial", zh: "琐碎的，不重要的", phonetic: "/ˈtrɪviəl/"),
        WordItem(en: "unprecedented", zh: "前所未有的", phonetic: "/ʌnˈpresɪdentɪd/"),
        WordItem(en: "virtuous", zh: "品德高尚的", phonetic: "/ˈvɜːtʃuəs/"),
        WordItem(en: "apprehensive", zh: "忧虑的，担心的", phonetic: "/ˌæprɪˈhensɪv/"),
        WordItem(en: "bolster", zh: "支撑，加强", phonetic: "/ˈbəʊlstə/"),
        WordItem(en: "clarity", zh: "清晰，明确", phonetic: "/ˈklærəti/"),
        WordItem(en: "dedicate", zh: "奉献，致力于", phonetic: "/ˈdedɪkeɪt/"),
        WordItem(en: "exquisite", zh: "精美的，雅致的", phonetic: "/ɪkˈskwɪzɪt/"),
        WordItem(en: "foster", zh: "促进，培养", phonetic: "/ˈfɒstə/"),
        WordItem(en: "gratify", zh: "使满意，使高兴", phonetic: "/ˈɡrætɪfaɪ/"),
        WordItem(en: "impartial", zh: "公正的，不偏不倚的", phonetic: "/ɪmˈpɑːʃl/"),
        WordItem(en: "jeopardy", zh: "危险，风险", phonetic: "/ˈdʒepədi/"),
        WordItem(en: "keen", zh: "热切的，敏锐的", phonetic: "/kiːn/"),
        WordItem(en: "lucrative", zh: "利润丰厚的", phonetic: "/ˈluːkrətɪv/"),
        WordItem(en: "modest", zh: "谦虚的，适中的", phonetic: "/ˈmɒdɪst/"),
        WordItem(en: "nostalgia", zh: "怀旧，乡愁", phonetic: "/nɒˈstældʒə/"),
        WordItem(en: "optimism", zh: "乐观主义", phonetic: "/ˈɒptɪmɪzəm/"),
        WordItem(en: "profound", zh: "深刻的，深远的", phonetic: "/prəˈfaʊnd/"),
        WordItem(en: "rigid", zh: "僵硬的，严格的", phonetic: "/ˈrɪdʒɪd/"),
        WordItem(en: "skeptical", zh: "怀疑的", phonetic: "/ˈskeptɪkl/"),
        WordItem(en: "tenacious", zh: "坚韧不拔的", phonetic: "/təˈneɪʃəs/"),
        WordItem(en: "underlying", zh: "根本的，潜在的", phonetic: "/ˌʌndəˈlaɪɪŋ/"),
        WordItem(en: "versatility", zh: "多面性，多才多艺", phonetic: "/ˌvɜːsəˈtɪləti/"),
        WordItem(en: "affluent", zh: "富裕的", phonetic: "/ˈæfluənt/"),
        WordItem(en: "burden", zh: "负担，重负", phonetic: "/ˈbɜːdn/"),
        WordItem(en: "candid", zh: "坦率的，直言不讳的", phonetic: "/ˈkændɪd/"),
        WordItem(en: "daunting", zh: "令人气馁的，艰巨的", phonetic: "/ˈdɔːntɪŋ/"),
        WordItem(en: "ethical", zh: "合乎道德的", phonetic: "/ˈeθɪkl/"),
        WordItem(en: "flourish", zh: "繁荣，茁壮成长", phonetic: "/ˈflʌrɪʃ/"),
        WordItem(en: "generous", zh: "慷慨的，大方的", phonetic: "/ˈdʒenərəs/"),
        WordItem(en: "humility", zh: "谦逊，谦虚", phonetic: "/hjuːˈmɪləti/"),
        WordItem(en: "inevitably", zh: "不可避免地", phonetic: "/ɪnˈevɪtəbli/"),
        WordItem(en: "judicious", zh: "明智审慎的", phonetic: "/dʒuˈdɪʃəs/"),
        WordItem(en: "knowledgeable", zh: "知识渊博的", phonetic: "/ˈnɒlɪdʒəbl/"),
        WordItem(en: "lament", zh: "惋惜，哀悼", phonetic: "/ləˈment/"),
        WordItem(en: "magnanimous", zh: "宽宏大量的", phonetic: "/mæɡˈnænɪməs/"),
        WordItem(en: "nurture", zh: "养育，培育", phonetic: "/ˈnɜːtʃə/"),
        WordItem(en: "paradigm", zh: "范式，典范", phonetic: "/ˈpærədaɪm/"),
        WordItem(en: "rigorous", zh: "严谨的，严密的", phonetic: "/ˈrɪɡərəs/"),
        WordItem(en: "sustain", zh: "维持，支撑", phonetic: "/səˈsteɪn/"),
        WordItem(en: "thrive", zh: "兴旺，蓬勃发展", phonetic: "/θraɪv/"),
        WordItem(en: "unveil", zh: "揭开，公布", phonetic: "/ʌnˈveɪl/"),
        WordItem(en: "vibrant", zh: "充满活力的", phonetic: "/ˈvaɪbrənt/"),
        WordItem(en: "wholesome", zh: "有益身心的", phonetic: "/ˈhəʊlsəm/"),
        WordItem(en: "yield", zh: "产生，产出，让步", phonetic: "/jiːld/"),
        WordItem(en: "advocate", zh: "提倡，拥护", phonetic: "/ˈædvəkeɪt/"),
        WordItem(en: "commodity", zh: "商品，货物", phonetic: "/kəˈmɒdəti/"),
        WordItem(en: "discipline", zh: "纪律，学科", phonetic: "/ˈdɪsəplɪn/"),
        WordItem(en: "eclectic", zh: "博采众长的，折衷的", phonetic: "/ɪˈklektɪk/"),
        WordItem(en: "famine", zh: "饥荒", phonetic: "/ˈfæmɪn/"),
        WordItem(en: "gregarious", zh: "爱交际的，群居的", phonetic: "/ɡrɪˈɡeəriəs/"),
        WordItem(en: "heritage", zh: "遗产，传统", phonetic: "/ˈherɪtɪdʒ/"),
        WordItem(en: "inherent", zh: "内在的，固有的", phonetic: "/ɪnˈhɪərənt/"),
        WordItem(en: "lucidity", zh: "明晰，清醒", phonetic: "/luˈsɪdəti/"),
        WordItem(en: "plausible", zh: "貌似合理的，说得通的", phonetic: "/ˈplɔːzəbl/")
    ]

    static let dailyBank: [WordItem] = [
        WordItem(en: "cozy", zh: "温暖舒适的", phonetic: "/ˈkəʊzi/"),
        WordItem(en: "crave", zh: "渴望，很想吃", phonetic: "/kreɪv/"),
        WordItem(en: "binge", zh: "狂吃狂看，放纵", phonetic: "/bɪndʒ/"),
        WordItem(en: "slacker", zh: "偷懒的人，摸鱼党", phonetic: "/ˈslækə/"),
        WordItem(en: "hangry", zh: "饿得发脾气的", phonetic: "/ˈhæŋɡri/"),
        WordItem(en: "savor", zh: "细细品味，享受", phonetic: "/ˈseɪvə/"),
        WordItem(en: "splurge", zh: "挥霍，大手大脚花钱", phonetic: "/splɜːdʒ/"),
        WordItem(en: "budget", zh: "预算，精打细算", phonetic: "/ˈbʌdʒɪt/"),
        WordItem(en: "decent", zh: "像样的，不错的", phonetic: "/ˈdiːsnt/"),
        WordItem(en: "awkward", zh: "尴尬的，别扭的", phonetic: "/ˈɔːkwəd/"),
        WordItem(en: "chill", zh: "放松，淡定；凉爽的", phonetic: "/tʃɪl/"),
        WordItem(en: "dizzy", zh: "头晕的，发晕的", phonetic: "/ˈdɪzi/"),
        WordItem(en: "exhausted", zh: "精疲力尽的", phonetic: "/ɪɡˈzɔːstɪd/"),
        WordItem(en: "fabulous", zh: "极好的，绝妙的", phonetic: "/ˈfæbjələs/"),
        WordItem(en: "gossip", zh: "八卦，闲聊", phonetic: "/ˈɡɒsɪp/"),
        WordItem(en: "hassle", zh: "麻烦事，折腾", phonetic: "/ˈhæsl/"),
        WordItem(en: "insomnia", zh: "失眠", phonetic: "/ɪnˈsɒmniə/"),
        WordItem(en: "joke", zh: "笑话，开玩笑", phonetic: "/dʒəʊk/"),
        WordItem(en: "knack", zh: "诀窍，本领", phonetic: "/næk/"),
        WordItem(en: "lazy", zh: "懒惰的，犯懒的", phonetic: "/ˈleɪzi/"),
        WordItem(en: "mood", zh: "心情，情绪", phonetic: "/muːd/"),
        WordItem(en: "nap", zh: "小睡，打盹", phonetic: "/næp/"),
        WordItem(en: "overjoyed", zh: "欣喜若狂的", phonetic: "/ˌəʊvəˈdʒɔɪd/"),
        WordItem(en: "pantry", zh: "食品储藏室", phonetic: "/ˈpæntri/"),
        WordItem(en: "quench", zh: "解渴，抑制", phonetic: "/kwentʃ/"),
        WordItem(en: "relax", zh: "放松，休息", phonetic: "/rɪˈlæks/"),
        WordItem(en: "snack", zh: "零食，小吃", phonetic: "/snæk/"),
        WordItem(en: "tired", zh: "疲倦的，累的", phonetic: "/taɪəd/"),
        WordItem(en: "upset", zh: "难过的，不高兴的", phonetic: "/ʌpˈset/"),
        WordItem(en: "vibe", zh: "氛围，感觉", phonetic: "/vaɪb/"),
        WordItem(en: "weekend", zh: "周末", phonetic: "/ˌwiːkˈend/"),
        WordItem(en: "yummy", zh: "美味的，好吃的", phonetic: "/ˈjʌmi/"),
        WordItem(en: "zealous", zh: "热情的，热心的", phonetic: "/ˈzeləs/"),
        WordItem(en: "appetite", zh: "胃口，食欲", phonetic: "/ˈæpɪtaɪt/"),
        WordItem(en: "blanket", zh: "毯子，被子", phonetic: "/ˈblæŋkɪt/"),
        WordItem(en: "comfort", zh: "安慰，舒适感", phonetic: "/ˈkʌmfət/"),
        WordItem(en: "diet", zh: "饮食，减肥食谱", phonetic: "/ˈdaɪət/"),
        WordItem(en: "excited", zh: "兴奋的，激动的", phonetic: "/ɪkˈsaɪtɪd/"),
        WordItem(en: "fragrant", zh: "芳香的，香喷喷的", phonetic: "/ˈfreɪɡrənt/"),
        WordItem(en: "grumpy", zh: "脾气暴躁的，爱发牢骚的", phonetic: "/ˈɡrʌmpi/"),
        WordItem(en: "hungry", zh: "饥饿的", phonetic: "/ˈhʌŋɡri/"),
        WordItem(en: "impatient", zh: "不耐烦的", phonetic: "/ɪmˈpeɪʃnt/"),
        WordItem(en: "jolly", zh: "快乐高兴的", phonetic: "/ˈdʒɒli/"),
        WordItem(en: "kindness", zh: "善良，好意", phonetic: "/ˈkaɪndnəs/"),
        WordItem(en: "lonely", zh: "孤独的，寂寞的", phonetic: "/ˈləʊnli/"),
        WordItem(en: "messy", zh: "凌乱的，乱糟糟的", phonetic: "/ˈmesi/"),
        WordItem(en: "naughty", zh: "顽皮的，淘气的", phonetic: "/ˈnɔːti/"),
        WordItem(en: "outgoing", zh: "外向的，开朗的", phonetic: "/ˈaʊtɡəʊɪŋ/"),
        WordItem(en: "picky", zh: "挑剔的，难伺候的", phonetic: "/ˈpɪki/"),
        WordItem(en: "quiet", zh: "安静的，清静的", phonetic: "/ˈkwaɪət/"),
        WordItem(en: "restless", zh: "坐立不安的，焦躁的", phonetic: "/ˈrestləs/"),
        WordItem(en: "sleepy", zh: "困倦的，瞌睡的", phonetic: "/ˈsliːpi/"),
        WordItem(en: "sweet", zh: "甜的，贴心的", phonetic: "/swiːt/"),
        WordItem(en: "treat", zh: "款待，特别享受的东西", phonetic: "/triːt/"),
        WordItem(en: "unwind", zh: "放松身心，解压", phonetic: "/ʌnˈwaɪnd/"),
        WordItem(en: "vacation", zh: "假期，度假", phonetic: "/veɪˈkeɪʃn/"),
        WordItem(en: "warmth", zh: "温暖，热情", phonetic: "/wɔːmθ/"),
        WordItem(en: "alarm", zh: "闹钟，警报", phonetic: "/əˈlɑːm/"),
        WordItem(en: "breeze", zh: "微风；轻而易举的事", phonetic: "/briːz/"),
        WordItem(en: "cranky", zh: "坏脾气的，烦躁的", phonetic: "/ˈkræŋki/"),
        WordItem(en: "delicious", zh: "美味的", phonetic: "/dɪˈlɪʃəs/"),
        WordItem(en: "energetic", zh: "精力充沛的", phonetic: "/ˌenəˈdʒetɪk/"),
        WordItem(en: "fuss", zh: "大惊小怪，折腾", phonetic: "/fʌs/"),
        WordItem(en: "greedy", zh: "贪吃的，贪婪的", phonetic: "/ˈɡriːdi/"),
        WordItem(en: "honest", zh: "诚实的，坦诚的", phonetic: "/ˈɒnɪst/"),
        WordItem(en: "inspire", zh: "鼓舞，启发", phonetic: "/ɪnˈspaɪə/"),
        WordItem(en: "juggle", zh: "同时应付多件事", phonetic: "/ˈdʒʌɡl/"),
        WordItem(en: "laundry", zh: "待洗的衣物，洗衣服", phonetic: "/ˈlɔːndri/"),
        WordItem(en: "mellow", zh: "平和的，悠闲的", phonetic: "/ˈmeləʊ/"),
        WordItem(en: "nostalgic", zh: "怀旧的", phonetic: "/nɒˈstældʒɪk/"),
        WordItem(en: "overwhelmed", zh: "不知所措的，压力山大的", phonetic: "/ˌəʊvəˈwelmd/"),
        WordItem(en: "picnic", zh: "野餐", phonetic: "/ˈpɪknɪk/"),
        WordItem(en: "quirky", zh: "古灵精怪的，怪有趣的", phonetic: "/ˈkwɜːki/"),
        WordItem(en: "relieved", zh: "松了一口气的", phonetic: "/rɪˈliːvd/"),
        WordItem(en: "spicy", zh: "辣的，辛辣的", phonetic: "/ˈspaɪsi/"),
        WordItem(en: "stubborn", zh: "固执的，倔犟的", phonetic: "/ˈstʌbən/"),
        WordItem(en: "sunshine", zh: "阳光，快乐之源", phonetic: "/ˈsʌnʃaɪn/"),
        WordItem(en: "takeaway", zh: "外卖；要点", phonetic: "/ˈteɪkəweɪ/"),
        WordItem(en: "urgent", zh: "紧急的，急迫的", phonetic: "/ˈɜːdʒənt/"),
        WordItem(en: "vegetable", zh: "蔬菜", phonetic: "/ˈvedʒtəbl/"),
        WordItem(en: "whisper", zh: "低声细语", phonetic: "/ˈwɪspə/"),
        WordItem(en: "workout", zh: "健身锻炼", phonetic: "/ˈwɜːkaʊt/"),
        WordItem(en: "cherish", zh: "珍惜，珍爱", phonetic: "/ˈtʃerɪʃ/"),
        WordItem(en: "dessert", zh: "甜点，甜品", phonetic: "/dɪˈzɜːt/"),
        WordItem(en: "enjoyable", zh: "令人愉快的", phonetic: "/ɪnˈdʒɔɪəbl/"),
        WordItem(en: "fond", zh: "喜欢的，钟爱的", phonetic: "/fɒnd/"),
        WordItem(en: "glad", zh: "高兴的，乐意的", phonetic: "/ɡlæd/"),
        WordItem(en: "hearty", zh: "丰盛的；热忱的", phonetic: "/ˈhɑːti/"),
        WordItem(en: "independent", zh: "独立的", phonetic: "/ˌɪndɪˈpendənt/"),
        WordItem(en: "joyful", zh: "喜悦的，快乐的", phonetic: "/ˈdʒɔɪfl/"),
        WordItem(en: "leisure", zh: "闲暇，休闲", phonetic: "/ˈleʒə/"),
        WordItem(en: "merry", zh: "愉快的，欢快的", phonetic: "/ˈmeri/"),
        WordItem(en: "neat", zh: "整洁的，不错的", phonetic: "/niːt/"),
        WordItem(en: "optimistic", zh: "乐观的", phonetic: "/ˌɒptɪˈmɪstɪk/"),
        WordItem(en: "peaceful", zh: "平静的，安宁的", phonetic: "/ˈpiːsfl/"),
        WordItem(en: "refresh", zh: "使恢复精神，刷新", phonetic: "/rɪˈfreʃ/"),
        WordItem(en: "satisfied", zh: "满意的，满足的", phonetic: "/ˈsætɪsfaɪd/"),
        WordItem(en: "thirsty", zh: "口渴的", phonetic: "/ˈθɜːsti/"),
        WordItem(en: "tidy", zh: "整洁的，收拾", phonetic: "/ˈtaɪdi/"),
        WordItem(en: "unique", zh: "独特的，独一无二的", phonetic: "/juˈniːk/"),
        WordItem(en: "valuable", zh: "珍贵的，有价值的", phonetic: "/ˈvæljuəbl/"),
        WordItem(en: "wonderful", zh: "美好的，精彩的", phonetic: "/ˈwʌndəfl/"),
        WordItem(en: "active", zh: "活跃的，积极的", phonetic: "/ˈæktɪv/"),
        WordItem(en: "balanced", zh: "均衡的，平衡的", phonetic: "/ˈbælənst/"),
        WordItem(en: "calm", zh: "冷静的，平静的", phonetic: "/kɑːm/"),
        WordItem(en: "delight", zh: "快乐，高兴", phonetic: "/dɪˈlaɪt/"),
        WordItem(en: "easygoing", zh: "随和的，好相处的", phonetic: "/ˌiːziˈɡəʊɪŋ/"),
        WordItem(en: "friendly", zh: "友好的", phonetic: "/ˈfrendli/"),
        WordItem(en: "genuine", zh: "真挚的，真诚的", phonetic: "/ˈdʒenjuɪn/"),
        WordItem(en: "hopeful", zh: "充满希望的", phonetic: "/ˈhəʊpfl/"),
        WordItem(en: "lively", zh: "活泼的，生气勃勃的", phonetic: "/ˈlaɪvli/"),
        WordItem(en: "patient", zh: "有耐心的", phonetic: "/ˈpeɪʃnt/"),
        WordItem(en: "playful", zh: "爱玩的，俏皮的", phonetic: "/ˈpleɪfl/"),
        WordItem(en: "sincere", zh: "真诚的，诚挚的", phonetic: "/sɪnˈsɪə/"),
        WordItem(en: "thoughtful", zh: "体贴的，考虑周到的", phonetic: "/ˈθɔːtfl/"),
        WordItem(en: "warm", zh: "温暖的，热心的", phonetic: "/wɔːm/"),
        WordItem(en: "bliss", zh: "极乐，巨大的幸福", phonetic: "/blɪs/"),
        WordItem(en: "curious", zh: "好奇的", phonetic: "/ˈkjʊəriəs/"),
        WordItem(en: "daring", zh: "大胆的，勇敢的", phonetic: "/ˈdeərɪŋ/"),
        WordItem(en: "eager", zh: "渴望的，热切的", phonetic: "/ˈiːɡə/"),
        WordItem(en: "gentle", zh: "温柔的，轻柔的", phonetic: "/ˈdʒentl/"),
        WordItem(en: "grateful", zh: "感激的，感谢的", phonetic: "/ˈɡreɪtfl/"),
        WordItem(en: "humble", zh: "谦逊的", phonetic: "/ˈhʌmbl/"),
        WordItem(en: "innocent", zh: "无辜的，纯真的", phonetic: "/ˈɪnəsnt/"),
        WordItem(en: "joy", zh: "欢乐，喜悦", phonetic: "/dʒɔɪ/")
    ]

    static let workBank: [WordItem] = [
        WordItem(en: "deadline", zh: "截止日期", phonetic: "/ˈdedlaɪn/"),
        WordItem(en: "feedback", zh: "反馈，意见", phonetic: "/ˈfiːdbæk/"),
        WordItem(en: "strategy", zh: "策略，战略", phonetic: "/ˈstrætədʒi/"),
        WordItem(en: "negotiate", zh: "谈判，协商", phonetic: "/nəˈɡəʊʃieɪt/"),
        WordItem(en: "collaborate", zh: "协作，合作", phonetic: "/kəˈlæbəreɪt/"),
        WordItem(en: "prioritize", zh: "按优先级排序", phonetic: "/praɪˈɒrətaɪz/"),
        WordItem(en: "efficiency", zh: "效率，效能", phonetic: "/ɪˈfɪʃnsi/"),
        WordItem(en: "revenue", zh: "收入，营收", phonetic: "/ˈrevənjuː/"),
        WordItem(en: "budget", zh: "预算", phonetic: "/ˈbʌdʒɪt/"),
        WordItem(en: "proposal", zh: "提案，方案", phonetic: "/prəˈpəʊzl/"),
        WordItem(en: "approval", zh: "批准，认可", phonetic: "/əˈpruːvl/"),
        WordItem(en: "handover", zh: "交接", phonetic: "/ˈhændəʊvə/"),
        WordItem(en: "onboarding", zh: "入职培训，新客导入", phonetic: "/ˈɒnbɔːdɪŋ/"),
        WordItem(en: "milestone", zh: "里程碑", phonetic: "/ˈmaɪlstəʊn/"),
        WordItem(en: "deliverable", zh: "交付成果", phonetic: "/dɪˈlɪvərəbl/"),
        WordItem(en: "stakeholder", zh: "利益相关方", phonetic: "/ˈsteɪkhəʊldə/"),
        WordItem(en: "escalate", zh: "升级（问题上报）", phonetic: "/ˈeskəleɪt/"),
        WordItem(en: "delegate", zh: "授权，委派任务", phonetic: "/ˈdelɪɡət/"),
        WordItem(en: "accountable", zh: "负有责任的", phonetic: "/əˈkaʊntəbl/"),
        WordItem(en: "transparent", zh: "透明公开的", phonetic: "/trænsˈpærənt/"),
        WordItem(en: "scalable", zh: "可扩展的", phonetic: "/ˈskeɪləbl/"),
        WordItem(en: "benchmark", zh: "基准，标杆", phonetic: "/ˈbentʃmɑːk/"),
        WordItem(en: "consolidate", zh: "整合，巩固", phonetic: "/kənˈsɒlɪdeɪt/"),
        WordItem(en: "streamline", zh: "精简优化（流程）", phonetic: "/ˈstriːmlaɪn/"),
        WordItem(en: "automate", zh: "使自动化", phonetic: "/ˈɔːtəmeɪt/"),
        WordItem(en: "align", zh: "对齐（目标或进度）", phonetic: "/əˈlaɪn/"),
        WordItem(en: "scope", zh: "范围，项目范围", phonetic: "/skəʊp/"),
        WordItem(en: "agenda", zh: "议程，日程安排", phonetic: "/əˈdʒendə/"),
        WordItem(en: "minutes", zh: "会议纪要", phonetic: "/ˈmɪnɪts/"),
        WordItem(en: "follow-up", zh: "后续跟进", phonetic: "/ˈfɒləʊ ʌp/"),
        WordItem(en: "commitment", zh: "承诺，投入", phonetic: "/kəˈmɪtmənt/"),
        WordItem(en: "bottleneck", zh: "瓶颈，阻碍环节", phonetic: "/ˈbɒtlnek/"),
        WordItem(en: "workaround", zh: "变通方案", phonetic: "/ˈwɜːkəraʊnd/"),
        WordItem(en: "trade-off", zh: "权衡取舍", phonetic: "/ˈtreɪd ɒf/"),
        WordItem(en: "redundancy", zh: "冗余；裁员", phonetic: "/rɪˈdʌndənsi/"),
        WordItem(en: "turnover", zh: "人员流动率；营业额", phonetic: "/ˈtɜːnəʊvə/"),
        WordItem(en: "retention", zh: "保留，留存率", phonetic: "/rɪˈtenʃn/"),
        WordItem(en: "incentive", zh: "激励，奖励措施", phonetic: "/ɪnˈsentɪv/"),
        WordItem(en: "quota", zh: "配额，指标", phonetic: "/ˈkwəʊtə/"),
        WordItem(en: "margin", zh: "利润率，边际", phonetic: "/ˈmɑːdʒɪn/"),
        WordItem(en: "overhead", zh: "日常管理费用，开销", phonetic: "/ˈəʊvəhed/"),
        WordItem(en: "invoice", zh: "发票", phonetic: "/ˈɪnvɔɪs/"),
        WordItem(en: "reimburse", zh: "报销，偿还", phonetic: "/ˌriːɪmˈbɜːs/"),
        WordItem(en: "procurement", zh: "采购", phonetic: "/prəˈkjʊəmənt/"),
        WordItem(en: "contract", zh: "合同", phonetic: "/ˈkɒntrækt/"),
        WordItem(en: "clause", zh: "条款", phonetic: "/klɔːz/"),
        WordItem(en: "renewal", zh: "续约，更新", phonetic: "/rɪˈnjuːəl/"),
        WordItem(en: "compliance", zh: "合规，遵从", phonetic: "/kəmˈplaɪəns/"),
        WordItem(en: "confidential", zh: "机密的，保密的", phonetic: "/ˌkɒnfɪˈdenʃl/"),
        WordItem(en: "liability", zh: "责任，负债", phonetic: "/ˌlaɪəˈbɪləti/"),
        WordItem(en: "dispute", zh: "纠纷，争议", phonetic: "/dɪˈspjuːt/"),
        WordItem(en: "settlement", zh: "结算，和解", phonetic: "/ˈsetlmənt/"),
        WordItem(en: "forecast", zh: "预测，预估", phonetic: "/ˈfɔːkɑːst/"),
        WordItem(en: "estimate", zh: "估算，估计", phonetic: "/ˈestɪmət/"),
        WordItem(en: "variance", zh: "差异，偏差", phonetic: "/ˈveəriəns/"),
        WordItem(en: "analytical", zh: "分析性的", phonetic: "/ˌænəˈlɪtɪkl/"),
        WordItem(en: "insight", zh: "洞察，深刻见解", phonetic: "/ˈɪnsaɪt/"),
        WordItem(en: "dashboard", zh: "仪表盘", phonetic: "/ˈdæʃbɔːd/"),
        WordItem(en: "metric", zh: "指标，度量", phonetic: "/ˈmetrɪk/"),
        WordItem(en: "conversion", zh: "转化率，转化", phonetic: "/kənˈvɜːʃn/"),
        WordItem(en: "segmentation", zh: "细分", phonetic: "/ˌseɡmenˈteɪʃn/"),
        WordItem(en: "monetization", zh: "商业化变现", phonetic: "/ˌmʌnɪtaɪˈzeɪʃn/"),
        WordItem(en: "churn", zh: "用户流失", phonetic: "/tʃɜːn/"),
        WordItem(en: "outreach", zh: "主动拓展联系", phonetic: "/ˈaʊtriːtʃ/"),
        WordItem(en: "prospect", zh: "潜在客户，前景", phonetic: "/ˈprɒspekt/"),
        WordItem(en: "pitch", zh: "推介陈述，路演提案", phonetic: "/pɪtʃ/"),
        WordItem(en: "demo", zh: "演示，示范", phonetic: "/ˈdeməʊ/"),
        WordItem(en: "prototype", zh: "原型", phonetic: "/ˈprəʊtətaɪp/"),
        WordItem(en: "iteration", zh: "迭代", phonetic: "/ˌɪtəˈreɪʃn/"),
        WordItem(en: "rollout", zh: "发布，上线推广", phonetic: "/ˈrəʊlaʊt/"),
        WordItem(en: "backlog", zh: "待办积压事项", phonetic: "/ˈbæklɒɡ/"),
        WordItem(en: "sprint", zh: "冲刺（敏捷迭代周期）", phonetic: "/sprɪnt/"),
        WordItem(en: "bandwidth", zh: "精力容量，带宽", phonetic: "/ˈbændwɪdθ/"),
        WordItem(en: "synergy", zh: "协同效应", phonetic: "/ˈsɪnədʒi/"),
        WordItem(en: "leverage", zh: "利用，借助杠杆", phonetic: "/ˈliːvərɪdʒ/"),
        WordItem(en: "initiative", zh: "举措，主动性", phonetic: "/ɪˈnɪʃətɪv/"),
        WordItem(en: "ownership", zh: "主人翁意识，归属责任", phonetic: "/ˈəʊnəʃɪp/"),
        WordItem(en: "empower", zh: "赋能，授权", phonetic: "/ɪmˈpaʊə/"),
        WordItem(en: "mentor", zh: "导师，指导者", phonetic: "/ˈmentɔː/"),
        WordItem(en: "coaching", zh: "辅导，带教", phonetic: "/ˈkəʊtʃɪŋ/"),
        WordItem(en: "recognition", zh: "认可，表彰", phonetic: "/ˌrekəɡˈnɪʃn/"),
        WordItem(en: "appraisal", zh: "绩效评估", phonetic: "/əˈpreɪzl/"),
        WordItem(en: "probation", zh: "试用期", phonetic: "/prəˈbeɪʃn/"),
        WordItem(en: "resignation", zh: "辞职，辞呈", phonetic: "/ˌrezɪɡˈneɪʃn/"),
        WordItem(en: "compensation", zh: "薪酬，补偿", phonetic: "/ˌkɒmpenˈseɪʃn/"),
        WordItem(en: "benefit", zh: "福利，益处", phonetic: "/ˈbenɪfɪt/"),
        WordItem(en: "flexible", zh: "灵活的，弹性的", phonetic: "/ˈfleksəbl/"),
        WordItem(en: "commute", zh: "通勤，上下班往返", phonetic: "/kəˈmjuːt/"),
        WordItem(en: "overtime", zh: "加班，加班费", phonetic: "/ˈəʊvətaɪm/"),
        WordItem(en: "absence", zh: "缺席，不在", phonetic: "/ˈæbsəns/"),
        WordItem(en: "substitute", zh: "替代者，替补", phonetic: "/ˈsʌbstɪtjuːt/"),
        WordItem(en: "vacancy", zh: "职位空缺", phonetic: "/ˈveɪkənsi/"),
        WordItem(en: "candidate", zh: "候选人", phonetic: "/ˈkændɪdət/"),
        WordItem(en: "referral", zh: "内推，推荐", phonetic: "/rɪˈfɜːrəl/"),
        WordItem(en: "credential", zh: "资历，证书", phonetic: "/krəˈdenʃl/"),
        WordItem(en: "portfolio", zh: "作品集；投资组合", phonetic: "/pɔːtˈfəʊliəʊ/"),
        WordItem(en: "qualification", zh: "资格，资历", phonetic: "/ˌkwɒlɪfɪˈkeɪʃn/"),
        WordItem(en: "proficiency", zh: "熟练度，精通", phonetic: "/prəˈfɪʃnsi/"),
        WordItem(en: "expertise", zh: "专业知识，专长", phonetic: "/ˌekspɜːˈtiːz/"),
        WordItem(en: "competence", zh: "胜任力，能力", phonetic: "/ˈkɒmpɪtəns/"),
        WordItem(en: "brainstorm", zh: "头脑风暴", phonetic: "/ˈbreɪnstɔːm/"),
        WordItem(en: "facilitate", zh: "促进，推动", phonetic: "/fəˈsɪlɪteɪt/"),
        WordItem(en: "mediate", zh: "调解，斡旋", phonetic: "/ˈmiːdieɪt/"),
        WordItem(en: "consensus", zh: "共识", phonetic: "/kənˈsensəs/"),
        WordItem(en: "clarify", zh: "澄清，阐明", phonetic: "/ˈklærəfaɪ/"),
        WordItem(en: "summarize", zh: "总结，概括", phonetic: "/ˈsʌməraɪz/"),
        WordItem(en: "articulate", zh: "清楚表达，善于表达的", phonetic: "/ɑːˈtɪkjuleɪt/"),
        WordItem(en: "assertive", zh: "坚定自信的，果断表达的", phonetic: "/əˈsɜːtɪv/"),
        WordItem(en: "concise", zh: "简洁的，言简意赅的", phonetic: "/kənˈsaɪs/"),
        WordItem(en: "diplomatic", zh: "圆滑的，讲究策略的", phonetic: "/ˌdɪpləˈmætɪk/"),
        WordItem(en: "persuasive", zh: "有说服力的", phonetic: "/pəˈsweɪsɪv/"),
        WordItem(en: "receptive", zh: "乐于接受的，虚心听的", phonetic: "/rɪˈseptɪv/"),
        WordItem(en: "responsive", zh: "响应迅速的，积极配合的", phonetic: "/rɪˈspɒnsɪv/"),
        WordItem(en: "accountability", zh: "问责制，责任担当", phonetic: "/əˌkaʊntəˈbɪləti/"),
        WordItem(en: "transparency", zh: "透明度", phonetic: "/trænsˈpærənsi/"),
        WordItem(en: "productivity", zh: "生产力，工作效率", phonetic: "/ˌprɒdʌkˈtɪvəti/"),
        WordItem(en: "profitability", zh: "盈利能力", phonetic: "/ˌprɒfɪtəˈbɪləti/"),
        WordItem(en: "sustainability", zh: "可持续性", phonetic: "/səˌsteɪnəˈbɪləti/"),
        WordItem(en: "competitiveness", zh: "竞争力", phonetic: "/kəmˈpetətɪvnəs/"),
        WordItem(en: "differentiation", zh: "差异化", phonetic: "/ˌdɪfərenʃiˈeɪʃn/")
    ]
}


/// Persisted daily cycling & random-timing state so app restarts never reset timers or repeat words.
struct VocabProgress: Codable, Equatable {
    var dayKey: String = ""
    var bankIndex: Int = -1
    var poolCount: Int = 0
    var cycleNumber: Int = 0
    var remaining: [Int] = []
    var shownToday: Int = 0
    var nextAt: TimeInterval = 0
    var lastWordIndex: Int = -1
    var lastPosition: Int = 0
    var lastWord: WordItem? = nil
}
