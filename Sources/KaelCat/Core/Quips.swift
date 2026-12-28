import Foundation

// Quip lines shown at random in a speech bubble above the kitten.
// Users edit them in Studio → Settings, one phrase per line (Return separates phrases).
enum Quips {
    static let maxLineLength = 80
    static let maxLines = 500

    static let defaultLines: [String] = [
        // 职场发疯篇
        "只要我够没用，就没人能利用我。",
        "工资就像大姨妈，一月一次一周没。",
        "上班是会呼吸的痛，下班是会跑的风。",
        "别和我谈理想，我的理想是不上班。",
        "只要我躺得够平，老板就割不到我。",
        "每天都在想辞职，但钱包不答应。",
        "老板画的饼太干，噎得我直翻白眼。",
        "拿三千块的工资，操三百万的心。",
        "我在公司的作用，就是拉低平均智商。",
        "别催了，再催我就要开始摆烂了。",
        "上班如上坟，全靠同事长得像人。",
        "我的耐心有限，就像我的年假一样。",
        "只要我不尴尬，尴尬的就是老板。",
        "工作使我快乐，快乐使我神经错乱。",
        "别人打工为了钱，我打工为了活着。",
        "今天的我，也是在工位上苟延残喘。",
        "别给我讲大道理，我就想早点下班。",
        "会议开了一整天，废话听了一箩筐。",
        "只要我装死装得像，活就落不到我头。",
        "每天早起的那一刻，我都想毁灭世界。",
        "职场如戏，全靠我演技不够被欺负。",
        "客户是上帝，但我只是个无神论者。",
        "别问我为什么叹气，问就是被工作气。",
        "别人升职加薪，我升血压加脂肪。",
        "只要我跑得够慢，困难就追不上我。",
        "上班摸鱼一时爽，一直摸鱼一直爽。",
        "我的电脑卡了，就像我的脑子一样。",
        "别跟我谈未来，我连明天都不想上班。",
        "只要我不辞职，老板就得继续发工资。",
        "每天都在假装很忙，其实脑子一片空。",
        "老板说要狼性，我只想当一只哈士奇。",
        "工作是做不完的，但命只有一条啊。",
        "只要我脸皮够厚，锅就甩不到我身上。",
        "别人加班为了梦，我加班为了不挨骂。",
        "每天下班那一刻，感觉自己重获新生。",
        "别对我抱有期待，我随时都会摆烂。",
        "职场哪有什么岁月静好，全靠我忍气吞声。",
        "我的灵魂已经下班，肉体还在工位。",
        "只要我够佛系，老板就气不到我。",
        "别问我方案怎么改，问就是再改亿遍。",
        "今天的KPI没完成，明天的我更绝望。",
        "上班就是用生命，换取微薄的窝囊费。",
        "只要我嘴够甜，同事就舍不得骂我。",
        "别人都在卷生卷死，我在原地躺得死死的。",
        "别跟我说加油，我怕我直接爆炸。",
        "每天都在演正常人，其实早就疯了。",
        "只要我不说话，就没人知道我摸鱼。",
        "老板的微笑，是我加班的死亡预告。",
        "今天的我，依然在为五斗米折断腰。",
        "上班是场修行，我修的是忍辱负重。",
        // 生活搞怪篇
        "钱包比脸还干净，心比钱包还要空。",
        "减肥是我一生的事业，可惜一直破产。",
        "熬最深的夜，敷最贵的面膜，吐最狠的槽。",
        "别人笑我太疯癫，我笑别人没钱花。",
        "我的睡眠质量很好，一闭眼就到天亮。",
        "只要我吃得够快，热量就追不上我。",
        "每天都在间歇性踌躇满志，持续性混吃等死。",
        "生活对我下手太狠，我只能以吃还吃。",
        "别问我瘦了没，问就是肉长得更结实。",
        "我的脾气很好，只要别惹我发疯。",
        "别人谈恋爱费钱，我单身省下几个亿。",
        "每天都在想吃什么，这是我唯一的追求。",
        "只要我睡得够晚，今天就不会结束。",
        "钱包空空如也，但我的食欲满满当当。",
        "生活不止眼前的苟且，还有明天的苟且。",
        "我是个有原则的人，我的原则就是没原则。",
        "别跟我谈人生，我的人生就是吃喝睡。",
        "只要我装得够傻，就没人能骗到我。",
        "今天的风儿好喧嚣，吹乱我昂贵的发型。",
        "别人都在奔赴山海，我在被窝里翻来覆去。",
        "我的脑子挺好使，就是经常找不到开关。",
        "只要我花钱够快，穷就追不上我。",
        "每天都在假装热爱生活，其实只想睡觉。",
        "别问我周末干嘛，问就是床上长蘑菇。",
        "我的颜值不稳定，有时好看有时一般。",
        "只要我不照镜子，我就是世界最美。",
        "生活就像一盒巧克力，我偏偏抓到苦的。",
        "别跟我比懒，我懒得跟你比。",
        "今天的我，依然是那个帅气的穷光蛋。",
        "只要我胃口好，没有什么困难过不去。",
        "别人都是人狠话不多，我是人怂话挺密。",
        "每天都在和床谈恋爱，根本舍不得分手。",
        "别问我为什么单身，问就是不想祸害人。",
        "我的运气挺好，每次抽奖都是谢谢惠顾。",
        "只要我心胸够宽广，就能装下更多零食。",
        "生活给了我一巴掌，我反手就是一顿烧烤。",
        "别跟我说早睡早起，我怕我睡不着起不来。",
        "今天的太阳挺暖和，晒得我直想冬眠。",
        "只要我忘性够大，烦恼就留不住我。",
        "别人都是靠脸吃饭，我是靠嘴疯狂吃饭。",
        "每天都在立Flag，每天都在光速打脸。",
        "别问我未来在哪，我连明天早饭都不知道。",
        "我的快乐很简单，有吃有喝有WiFi。",
        "只要我够乐观，穷也是一种别样体验。",
        "生活就像一场戏，我却拿了跑龙套剧本。",
        "别跟我谈格局，我的格局只有饭碗大小。",
        "今天的我，也是在努力呼吸空气的一天。",
        "只要我跑得够快，寂寞就追不上我。",
        "别人都在追求诗和远方，我只追求空调WiFi。",
        "愿你历尽千帆，归来依然还是个干饭人。"
    ]

    /// Extra built-in phrase packs (user-editable phrases always live in the Custom pack).
    static let gentleLines: [String] = [
        "今天也辛苦啦，摸摸头。",
        "慢一点没关系，我在陪你。",
        "喝口水吧，润润嗓子再忙。",
        "你已经做得很好了，真的。",
        "累了就眨眨眼，看看窗外。",
        "先把肩膀放松，深呼吸一下。",
        "小猫咪批准你休息五分钟。",
        "别怕，天塌下来有高个子顶着。",
        "阳光正好，适合晒晒心情。",
        "你的努力，时间都记得。",
        "不完美也很可爱呀。",
        "把烦恼折成纸飞机飞走吧。",
        "记得按时吃饭，胃会开心的。",
        "今晚早点睡，梦里没有工作。",
        "你笑起来比小鱼干还甜。",
        "本喵今日份的好运分给你。",
        "风雨再大，也有小猫等你下班。",
        "保持热爱，也要保持好眠。",
        "一点点进步，也值得撒花。",
        "别皱眉头啦，会长皱纹的。",
        "世界很吵，你可以戴耳机。",
        "允许自己偶尔当一颗废柴。",
        "生活甜甜，好运连连。",
        "山高路远，来日方长嘛。",
        "此刻的安静，就是小幸福。",
        "摸摸口袋，今天也有小确幸。",
        "不着急，花都有它的花期。",
        "你值得所有温柔和偏爱。",
        "伸个懒腰，把疲惫甩掉。",
        "平凡的一天也在闪闪发光。",
        "心里装着棉花糖，看什么都是软的。",
        "好好生活，慢慢相遇。",
        "今天也要做自己的太阳。",
        "陪你把普通的日子过成诗。",
        "愿你眼里有光，心中有爱。",
        "万事顺遂，毫无蹉跎。"
    ]

    static let englishLines: [String] = [
        "Coffee first, chaos later.",
        "Purr-fectly unbothered.",
        "You got this, human.",
        "Take a breath. Stretch a paw.",
        "Small steps still move you forward.",
        "Nap now, conquer later.",
        "Zero thoughts, full belly.",
        "Be soft. Be brave.",
        "Hydrate or cried-rate.",
        "Today is a fresh page.",
        "Less rush, more purr.",
        "Rest is productive too.",
        "Chasing sunbeams, not deadlines.",
        "Kindness looks good on you.",
        "Good things take time.",
        "Shine without burning out.",
        "Stay curious, stay fluffy.",
        "One thing at a time.",
        "Dream big, nap bigger.",
        "You are enough, exactly as you are.",
        "Make today ridiculously good.",
        "Keep going, softly.",
        "Serotonin loading...",
        "Sniff the flowers, skip the drama.",
        "Tiny wins count twice.",
        "Calm mind, happy cat.",
        "Work hard, cuddle harder.",
        "Breathe in peace, breathe out stress.",
        "Life is short. Pet the cat.",
        "Slow down to speed up.",
        "Magic happens outside comfort zones.",
        "Be your own kind of happy.",
        "Stars can't shine without darkness.",
        "Collect moments, not things.",
        "A little progress is still progress.",
        "Home is where the cat is."
    ]

    static let cooldownSeconds: [Double] = [15, 30, 60, 120]

    /// Phrase pack: 0 roast 100 lines, 1 gentle, 2 English, 3 user custom lines.
    static func lines(forPreset preset: Int, custom: [String]) -> [String] {
        switch preset {
        case 0: return defaultLines
        case 1: return gentleLines
        case 2: return englishLines
        default: return custom.isEmpty ? defaultLines : custom
        }
    }

    static func cooldownAllowed(now: Double, lastShownAt: Double, cooldown: Double) -> Bool {
        guard now.isFinite, lastShownAt.isFinite, cooldown.isFinite, cooldown >= 0 else { return false }
        return now - lastShownAt >= cooldown
    }

    /// Splits a multi-line editor string into clean phrases: one phrase per Return,
    /// blanks dropped, duplicates removed (order preserved), length capped.
    static func normalize(_ text: String) -> [String] {
        let cleaned = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2028}", with: "\n")
        var seen = Set<String>()
        var lines: [String] = []
        for raw in cleaned.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            if line.count > maxLineLength {
                line = String(line.prefix(maxLineLength))
            }
            if seen.insert(line).inserted {
                lines.append(line)
                if lines.count >= maxLines { break }
            }
        }
        return lines
    }

    /// Loads custom phrases from `url`; a missing or empty file falls back to the built-in list.
    static func load(from url: URL) -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            return defaultLines
        }
        let lines = normalize(text)
        return lines.isEmpty ? defaultLines : lines
    }

    static func save(_ lines: [String], to url: URL) throws {
        let text = (lines.isEmpty ? defaultLines : lines).joined(separator: "\n") + "\n"
        try Roster.atomicWrite(file: url, text: text)
    }

    /// Interface labels kept next to the phrases so the Studio stays localized.
    struct Labels {
        let section: String
        let toggle: String
        let edit: String
        let countUnit: String
        let dialogTitle: String
        let dialogHint: String
        let save: String
        let cancel: String
        let reset: String
    }

    static func labels(_ lang: Int) -> Labels {
        switch lang {
        case 1: // 繁體中文
            return Labels(
                section: "小貓語錄",
                toggle: "不時說一句（氣泡）",
                edit: "編輯語錄",
                countUnit: "句",
                dialogTitle: "編輯小貓語錄",
                dialogHint: "每行一句（回車換行），小貓會不定時隨機顯示其中一句。留空保存則恢復默認 100 句。",
                save: "保存",
                cancel: "取消",
                reset: "恢復默認"
            )
        case 2: // English
            return Labels(
                section: "Cat quips",
                toggle: "Show a random quip now and then",
                edit: "Edit quips",
                countUnit: "lines",
                dialogTitle: "Edit cat quips",
                dialogHint: "One quip per line (press Return to separate). The kitten shows a random line every so often. Save an empty list to restore the default 100.",
                save: "Save",
                cancel: "Cancel",
                reset: "Restore defaults"
            )
        case 3: // 日本語
            return Labels(
                section: "ねこのひとこと",
                toggle: "ときどき吹き出しでひとこと",
                edit: "ひとことを編集",
                countUnit: "件",
                dialogTitle: "ねこのひとことを編集",
                dialogHint: "1行に1つ（Returnで区切る）。保存した中からランダムに表示します。空のまま保存すると既定の100件に戻ります。",
                save: "保存",
                cancel: "キャンセル",
                reset: "既定に戻す"
            )
        case 4: // 한국어
            return Labels(
                section: "고양이 한마디",
                toggle: "가끔 말풍선으로 한마디",
                edit: "한마디 편집",
                countUnit: "개",
                dialogTitle: "고양이 한마디 편집",
                dialogHint: "한 줄에 한 마디씩(Return으로 구분). 저장한 문장 중 하나를 무작위로 보여 줍니다. 비운 채 저장하면 기본 100개로 복원됩니다.",
                save: "저장",
                cancel: "취소",
                reset: "기본값 복원"
            )
        default: // 简体中文
            return Labels(
                section: "小猫语录",
                toggle: "不定时冒一句（气泡）",
                edit: "编辑语录",
                countUnit: "句",
                dialogTitle: "编辑小猫语录",
                dialogHint: "每行一句（回车换行），小猫会不定时随机显示其中一句。留空保存则恢复默认 100 句。",
                save: "保存",
                cancel: "取消",
                reset: "恢复默认"
            )
        }
    }
}