import Foundation

final class AppLocale {
    static let nativeNames: [String] = ["简体中文", "繁體中文", "English", "日本語", "한국어"]
    static let cursorToyCount = 7

    let trayText: String
    let studioTitle: String
    let stageTitle: String
    let hotkeyHint: String
    let tabLook: String
    let tabCursor: String
    let tabActions: String
    let tabSettings: String
    let coatSection: String
    let randomCoat: String
    let sizeSection: String
    let volumeSection: String
    let yarnLabel: String
    let captureHideLabel: String
    let languageSection: String
    let cursorSection: String
    let cursorSafeNote: String
    let cursorImport: String
    let laserTrailLabel: String
    let toyReactionLabel: String
    let cursorDialogTitle: String
    let pause: String
    let resume: String
    let quit: String
    let mute: String
    let timeout: String
    let runningNote: String
    let pausedNote: String
    let coats: [String]
    let cursors: [String]
    let sizes: [String]
    let studioActions: [String]
    let quickChips: [String]

    init(
        trayText: String,
        studioTitle: String,
        stageTitle: String,
        hotkeyHint: String,
        tabLook: String,
        tabCursor: String,
        tabActions: String,
        tabSettings: String,
        coatSection: String,
        randomCoat: String,
        sizeSection: String,
        cursorSection: String,
        cursorSafeNote: String,
        cursorImport: String,
        laserTrailLabel: String,
        toyReactionLabel: String,
        cursorDialogTitle: String,
        volumeSection: String,
        yarnLabel: String,
        captureHideLabel: String,
        languageSection: String,
        pause: String,
        resume: String,
        quit: String,
        mute: String,
        timeout: String,
        runningNote: String,
        pausedNote: String,
        coats: [String],
        cursors: [String],
        sizes: [String],
        studioActions: [String],
        quickChips: [String]
    ) {
        self.trayText = trayText
        self.studioTitle = studioTitle
        self.stageTitle = stageTitle
        self.hotkeyHint = hotkeyHint
        self.tabLook = tabLook
        self.tabCursor = tabCursor
        self.tabActions = tabActions
        self.tabSettings = tabSettings
        self.coatSection = coatSection
        self.randomCoat = randomCoat
        self.sizeSection = sizeSection
        self.cursorSection = cursorSection
        self.cursorSafeNote = cursorSafeNote
        self.cursorImport = cursorImport
        self.laserTrailLabel = laserTrailLabel
        self.toyReactionLabel = toyReactionLabel
        self.cursorDialogTitle = cursorDialogTitle
        self.volumeSection = volumeSection
        self.yarnLabel = yarnLabel
        self.captureHideLabel = captureHideLabel
        self.languageSection = languageSection
        self.pause = pause
        self.resume = resume
        self.quit = quit
        self.mute = mute
        self.timeout = timeout
        self.runningNote = runningNote
        self.pausedNote = pausedNote
        self.coats = coats
        self.cursors = cursors
        self.sizes = sizes
        self.studioActions = studioActions
        self.quickChips = quickChips
    }

    static let all: [AppLocale] = [
        // 0: Simplified Chinese (zh-CN)
        AppLocale(
            trayText: "PawCursor · Option+P 或点击菜单栏打开面板",
            studioTitle: "PawCursor Studio",
            stageTitle: "实时互动舞台",
            hotkeyHint: "按 Option+P 随时打开/隐藏面板；关闭窗口仅隐藏，小猫继续在桌面陪伴。",
            tabLook: "外观花色",
            tabCursor: "鼠标指针",
            tabActions: "动作预览",
            tabSettings: "音效设置",
            coatSection: "选择伙伴",
            randomCoat: "随机换一只",
            sizeSection: "猫咪体型",
            cursorSection: "逗猫鼠标指针",
            cursorSafeNote: "退出自动恢复默认",
            cursorImport: "导入图片…",
            laserTrailLabel: "激光红点尾迹",
            toyReactionLabel: "猫咪玩具联动",
            cursorDialogTitle: "选择自定义鼠标指针 (.png / .icns / .cur / .ico)",
            volumeSection: "音效音量",
            yarnLabel: "拖动鼠标时显示毛线球",
            captureHideLabel: "截图 / 录屏 / 投屏时隐藏伙伴",
            languageSection: "界面语言",
            pause: "暂停跟随",
            resume: "继续跟随",
            quit: "退出 PawCursor",
            mute: "静音",
            timeout: "启动超时",
            runningNote: "正在桌面陪伴中",
            pausedNote: "已暂停桌面跟随",
            coats: ["黑猫", "橘猫", "白猫·灰心", "三花", "美短银虎", "狸花", "暹罗猫", "奶牛猫", "布偶猫", "英短蓝猫", "金渐层", "银渐层", "小熊猫", "凯米尔色缅因", "小熊猫·蜜糖", "小熊猫·银霜", "赤狐", "雪狐", "柴犬·年糕", "黑柴·芝麻", "白兔·团子", "奶茶兔", "垂耳兔·可可", "小企鹅·阿蓝", "小企鹅·海盐", "浣熊·栗子", "灰浣熊", "小鸡·布丁", "银狐·月影", "白柴·汤圆", "蜜糖浣熊", "小企鹅·暮色", "小鸡·桃酥", "小鸡·雪球", "叙利亚·金丝熊", "叙利亚·金丝熊", "叙利亚·金色白腰", "叙利亚·奶油", "叙利亚·黑白花", "叙利亚·肉桂", "加卡利亚·三线原色", "加卡利亚·紫仓", "加卡利亚·银狐", "加卡利亚·金狐", "加卡利亚·冬白", "坎贝尔·一线原色", "坎贝尔·琥珀", "坎贝尔·黑白花", "坎贝尔·斑驳奶茶", "罗伯·沙金白眉", "罗伯·白脸", "罗伯·白花", "罗伯·蓝灰白眉", "罗伯·雪球", "中国·棕灰原色", "中国·显白斑", "中国·白底背线", "中国·雾蓝", "中国·杏仁斑", "奶蛙·抱肚子", "奶蛙·呆站", "奶蛙·柠檬黄", "奶蛙·小黄裤", "蛇·青竹", "蛇·玉米", "蛇·黑白王", "守宫·豹纹", "守宫·橘子", "壁虎·雾蓝", "红眼树蛙", "蓝色箭毒蛙", "池塘小蛙", "小蜜蜂", "蓝闪蝶", "七星瓢虫", "雪貂·可可", "雪貂·雪绒", "雪貂·银霜", "黄鼠狼·秋麦", "黄鼠狼·赤茶", "小黄鸭", "绿头鸭", "鹦鹉·青柠", "鹦鹉·海蓝", "鹦鹉·绯红", "小麻雀·栗栗", "小麻雀·麦芽", "乌鸦·墨羽", "乌鸦·银背"],
            cursors: ["系统默认", "激光红点", "小鱼干", "毛线球", "逗猫羽毛", "小老鼠", "自定义指针"],
            sizes: ["小号", "中号", "大号"],
            studioActions: ["洗脸", "踩奶", "飞扑跳跃", "喵一声", "左爪拍击", "右爪拍击", "双爪拍击", "团身翻滚", "开心转圈", "转晕跌倒", "睡觉打盹", "伸懒腰醒来"],
            quickChips: ["洗脸", "踩奶", "三连拍"]
        ),
        // 1: Traditional Chinese (zh-TW)
        AppLocale(
            trayText: "PawCursor · Option+P 或點按選單列開啟面板",
            studioTitle: "PawCursor Studio",
            stageTitle: "即時互動舞台",
            hotkeyHint: "按 Option+P 隨時打開/隱藏面板；關閉視窗僅隱藏，小貓繼續陪伴桌面。",
            tabLook: "外觀花色",
            tabCursor: "滑鼠指標",
            tabActions: "動作預覽",
            tabSettings: "音效設定",
            coatSection: "選擇夥伴",
            randomCoat: "隨機換一隻",
            sizeSection: "貓咪體型",
            cursorSection: "逗貓滑鼠指標",
            cursorSafeNote: "退出自動還原預設",
            cursorImport: "匯入圖片…",
            laserTrailLabel: "雷射紅點尾跡",
            toyReactionLabel: "貓咪玩具聯動",
            cursorDialogTitle: "選擇自訂滑鼠指標 (.png / .icns / .cur / .ico)",
            volumeSection: "音效音量",
            yarnLabel: "拖動滑鼠時顯示毛線球",
            captureHideLabel: "截圖 / 錄影 / 投屏時隱藏夥伴",
            languageSection: "介面語言",
            pause: "暫停跟隨",
            resume: "繼續跟隨",
            quit: "退出 PawCursor",
            mute: "靜音",
            timeout: "啟動逾時",
            runningNote: "正在桌面陪伴中",
            pausedNote: "已暫停桌面跟隨",
            coats: ["黑貓", "橘貓", "白貓·灰心", "三花", "美短銀虎", "狸花", "暹羅貓", "乳牛貓", "布偶貓", "英短藍貓", "金漸層", "銀漸層", "小貓熊", "凱米爾色緬因", "小熊猫·蜜糖", "小熊猫·银霜", "赤狐", "雪狐", "柴犬·年糕", "黑柴·芝麻", "白兔·团子", "奶茶兔", "垂耳兔·可可", "小企鹅·阿蓝", "小企鹅·海盐", "浣熊·栗子", "灰浣熊", "小鸡·布丁", "银狐·月影", "白柴·汤圆", "蜜糖浣熊", "小企鹅·暮色", "小鸡·桃酥", "小鸡·雪球", "叙利亚·金丝熊", "叙利亚·金丝熊", "叙利亚·金色白腰", "叙利亚·奶油", "叙利亚·黑白花", "叙利亚·肉桂", "加卡利亚·三线原色", "加卡利亚·紫仓", "加卡利亚·银狐", "加卡利亚·金狐", "加卡利亚·冬白", "坎贝尔·一线原色", "坎贝尔·琥珀", "坎贝尔·黑白花", "坎贝尔·斑驳奶茶", "罗伯·沙金白眉", "罗伯·白脸", "罗伯·白花", "罗伯·蓝灰白眉", "罗伯·雪球", "中国·棕灰原色", "中国·显白斑", "中国·白底背线", "中国·雾蓝", "中国·杏仁斑", "奶蛙·抱肚子", "奶蛙·呆站", "奶蛙·柠檬黄", "奶蛙·小黄裤", "蛇·青竹", "蛇·玉米", "蛇·黑白王", "守宫·豹纹", "守宫·橘子", "壁虎·雾蓝", "红眼树蛙", "蓝色箭毒蛙", "池塘小蛙", "小蜜蜂", "蓝闪蝶", "七星瓢虫", "雪貂·可可", "雪貂·雪绒", "雪貂·银霜", "黄鼠狼·秋麦", "黄鼠狼·赤茶", "小黄鸭", "绿头鸭", "鹦鹉·青柠", "鹦鹉·海蓝", "鹦鹉·绯红", "小麻雀·栗栗", "小麻雀·麦芽", "乌鸦·墨羽", "乌鸦·银背"],
            cursors: ["系統預設", "雷射紅點", "小魚乾", "毛線球", "逗貓羽毛", "小老鼠", "自訂指標"],
            sizes: ["小號", "中號", "大號"],
            studioActions: ["洗臉", "踩奶", "飛撲跳躍", "喵一聲", "左爪拍擊", "右爪拍擊", "雙爪拍擊", "團身翻滾", "開心轉圈", "轉暈跌倒", "睡覺打盹", "伸懶腰醒來"],
            quickChips: ["洗臉", "踩奶", "三連拍"]
        ),
        // 2: English (en)
        AppLocale(
            trayText: "PawCursor · Option+P or click menu bar for Studio",
            studioTitle: "PawCursor Studio",
            stageTitle: "Live Stage",
            hotkeyHint: "Press Option+P anytime to toggle this window. Closing hides it while your kitten stays active.",
            tabLook: "Coats",
            tabCursor: "Cursor",
            tabActions: "Actions",
            tabSettings: "Settings",
            coatSection: "Choose a pet",
            randomCoat: "Surprise Me",
            sizeSection: "Kitten Size",
            cursorSection: "Toy Pointer",
            cursorSafeNote: "Auto-restores on exit",
            cursorImport: "Import…",
            laserTrailLabel: "Laser Trail",
            toyReactionLabel: "Cat Toy React",
            cursorDialogTitle: "Choose Custom Cursor (.png / .icns / .cur / .ico)",
            volumeSection: "Sound Volume",
            yarnLabel: "Show yarn ball when dragging",
            captureHideLabel: "Hide companions from screenshots & recording",
            languageSection: "Interface Language",
            pause: "Pause",
            resume: "Resume",
            quit: "Quit PawCursor",
            mute: "Mute",
            timeout: "Startup timed out",
            runningNote: "Active on desktop",
            pausedNote: "Paused on desktop",
            coats: ["Black Cat", "Orange", "White Heart", "Calico", "Silver Tabby", "Mackerel", "Siamese", "Tuxedo", "Ragdoll", "British Blue", "Golden", "Silver Mist", "Red Panda", "Cameo Maine Coon", "Honey red panda", "Frost red panda", "Red fox", "Arctic fox", "Honey Shiba", "Sesame Shiba", "Snow bunny", "Milk tea bunny", "Cocoa lop", "Blue penguin", "Mint penguin", "Chestnut raccoon", "Grey raccoon", "Chick", "Moon fox", "Snow Shiba", "Honey raccoon", "Dusk penguin", "Peach chick", "Snow chick", "Syr. Golden", "Syr. Golden", "Syr. Banded", "Syr. Cream", "Syr. Pied", "Syr. Cinnamon", "WW Agouti", "WW Sapphire", "WW Pearl", "WW Honey", "WW Winter", "Camp. Agouti", "Camp. Argente", "Camp. Mottled", "Camp. Latte", "Robo Sand", "Robo White face", "Robo Pied", "Robo Blue", "Robo Snow", "CN Agouti", "CN Spotted", "CN White", "CN Slate", "CN Almond", "Belly hug", "Daydream", "Lemon", "Smiley shorts", "Bamboo", "Candy corn", "Kingsnake", "Leopard gecko", "Tangerine gecko", "Lagoon gecko", "Red-eyed tree frog", "Blue dart frog", "Pond frog", "Bumblebee", "Blue morpho", "Ladybird", "Sable ferret", "Ivory ferret", "Silver ferret", "Wheat weasel", "Russet weasel", "Duckling", "Mallard", "Lime parrot", "Lagoon parrot", "Scarlet parrot", "Chestnut sparrow", "Malt sparrow", "Midnight crow", "Hooded crow"],
            cursors: ["System Default", "Laser Dot", "Dried Fish", "Yarn Ball", "Feather Toy", "Toy Mouse", "Custom Image"],
            sizes: ["Small", "Medium", "Large"],
            studioActions: ["Wash Face", "Knead", "Pounce Leap", "Meow", "Left Swat", "Right Swat", "Both Swat", "Roll Over", "Happy Spin", "Dizzy Fall", "Take a Nap", "Stretch Wake"],
            quickChips: ["Wash", "Knead", "3 Swats"]
        ),
        // 3: Japanese (ja)
        AppLocale(
            trayText: "PawCursor · Option+P またはメニューバーで設定を開く",
            studioTitle: "PawCursor Studio",
            stageTitle: "ライブステージ",
            hotkeyHint: "Option+P でいつでも開閉できます。閉じても子猫はデスクトップに残ります。",
            tabLook: "毛色",
            tabCursor: "ポインタ",
            tabActions: "アクション",
            tabSettings: "設定",
            coatSection: "仲間を選ぶ",
            randomCoat: "ランダム",
            sizeSection: "サイズ",
            cursorSection: "おもちゃポインタ",
            cursorSafeNote: "終了時に自動復元",
            cursorImport: "画像を選択…",
            laserTrailLabel: "レーザー軌跡",
            toyReactionLabel: "猫の反応連動",
            cursorDialogTitle: "カスタムポインタを選択 (.png / .icns / .cur / .ico)",
            volumeSection: "効果音の音量",
            yarnLabel: "ドラッグ時に毛糸玉を表示",
            captureHideLabel: "パートナーをスクショ・録画・画面共有に映らない",
            languageSection: "表示言語",
            pause: "一時停止",
            resume: "再開",
            quit: "終了する",
            mute: "ミュート",
            timeout: "起動がタイムアウトしました",
            runningNote: "デスクトップで稼働中",
            pausedNote: "一時停止中",
            coats: ["黒猫", "茶トラ", "白猫ハート", "三毛猫", "アメショ", "キジトラ", "シャム猫", "ハチワレ", "ラグドール", "ブリブルー", "金シェード", "銀シェード", "レッサーパンダ", "カメオメインクーン", "Honey red panda", "Frost red panda", "Red fox", "Arctic fox", "Honey Shiba", "Sesame Shiba", "Snow bunny", "Milk tea bunny", "Cocoa lop", "Blue penguin", "Mint penguin", "Chestnut raccoon", "Grey raccoon", "Chick", "Moon fox", "Snow Shiba", "Honey raccoon", "Dusk penguin", "Peach chick", "Snow chick", "Syr. Golden", "Syr. Golden", "Syr. Banded", "Syr. Cream", "Syr. Pied", "Syr. Cinnamon", "WW Agouti", "WW Sapphire", "WW Pearl", "WW Honey", "WW Winter", "Camp. Agouti", "Camp. Argente", "Camp. Mottled", "Camp. Latte", "Robo Sand", "Robo White face", "Robo Pied", "Robo Blue", "Robo Snow", "CN Agouti", "CN Spotted", "CN White", "CN Slate", "CN Almond", "Belly hug", "Daydream", "Lemon", "Smiley shorts", "Bamboo", "Candy corn", "Kingsnake", "Leopard gecko", "Tangerine gecko", "Lagoon gecko", "Red-eyed tree frog", "Blue dart frog", "Pond frog", "Bumblebee", "Blue morpho", "Ladybird", "Sable ferret", "Ivory ferret", "Silver ferret", "Wheat weasel", "Russet weasel", "Duckling", "Mallard", "Lime parrot", "Lagoon parrot", "Scarlet parrot", "Chestnut sparrow", "Malt sparrow", "Midnight crow", "Hooded crow"],
            cursors: ["システム標準", "レーザー赤点", "煮干し", "毛糸玉", "猫じゃらし", "ネズミ玩具", "カスタム画像"],
            sizes: ["小", "中", "大"],
            studioActions: ["顔洗い", "ふみふみ", "飛びつき", "にゃー", "左パンチ", "右パンチ", "両手パンチ", "ごろりん", "ハッピー回転", "めまい転び", "おやすみ", "のび〜起床"],
            quickChips: ["顔洗い", "ふみ", "3連打"]
        ),
        // 4: Korean (ko)
        AppLocale(
            trayText: "PawCursor · Option+P 또는 메뉴 막대에서 패널 열기",
            studioTitle: "PawCursor Studio",
            stageTitle: "실시간 무대",
            hotkeyHint: "Option+P 로 언제든 패널을 열 수 있습니다. 창을 닫아도 고양이는 계속 함께합니다.",
            tabLook: "털색",
            tabCursor: "커서",
            tabActions: "동작",
            tabSettings: "설정",
            coatSection: "친구 선택",
            randomCoat: "랜덤 뽑기",
            sizeSection: "고양이 크기",
            cursorSection: "장난감 커서",
            cursorSafeNote: "종료 시 자동 복원",
            cursorImport: "이미지 불러오기…",
            laserTrailLabel: "레이저 잔상",
            toyReactionLabel: "고양이 반응 연동",
            cursorDialogTitle: "사용자 지정 커서 선택 (.png / .icns / .cur / .ico)",
            volumeSection: "효과음 음량",
            yarnLabel: "드래그 시 실타래 표시",
            captureHideLabel: "스크린샷 · 녹화 · 화면 공유에서 친구 숨기기",
            languageSection: "인터페이스 언어",
            pause: "일시정지",
            resume: "다시 시작",
            quit: "PawCursor 종료",
            mute: "음소거",
            timeout: "시작 시간 초과",
            runningNote: "바탕화면에서 활동 중",
            pausedNote: "일시정지됨",
            coats: ["검은 냥이", "치즈 태비", "하트 백냥", "삼색 냥이", "실버 태비", "고등어냥", "샴 고양이", "턱시도냥", "랙돌", "블루 숏헤어", "골드 셰이드", "실버 셰이드", "레서판다", "카메오 메인쿤", "Honey red panda", "Frost red panda", "Red fox", "Arctic fox", "Honey Shiba", "Sesame Shiba", "Snow bunny", "Milk tea bunny", "Cocoa lop", "Blue penguin", "Mint penguin", "Chestnut raccoon", "Grey raccoon", "Chick", "Moon fox", "Snow Shiba", "Honey raccoon", "Dusk penguin", "Peach chick", "Snow chick", "Syr. Golden", "Syr. Golden", "Syr. Banded", "Syr. Cream", "Syr. Pied", "Syr. Cinnamon", "WW Agouti", "WW Sapphire", "WW Pearl", "WW Honey", "WW Winter", "Camp. Agouti", "Camp. Argente", "Camp. Mottled", "Camp. Latte", "Robo Sand", "Robo White face", "Robo Pied", "Robo Blue", "Robo Snow", "CN Agouti", "CN Spotted", "CN White", "CN Slate", "CN Almond", "Belly hug", "Daydream", "Lemon", "Smiley shorts", "Bamboo", "Candy corn", "Kingsnake", "Leopard gecko", "Tangerine gecko", "Lagoon gecko", "Red-eyed tree frog", "Blue dart frog", "Pond frog", "Bumblebee", "Blue morpho", "Ladybird", "Sable ferret", "Ivory ferret", "Silver ferret", "Wheat weasel", "Russet weasel", "Duckling", "Mallard", "Lime parrot", "Lagoon parrot", "Scarlet parrot", "Chestnut sparrow", "Malt sparrow", "Midnight crow", "Hooded crow"],
            cursors: ["시스템 기본", "레이저 포인트", "말린 생선", "털실 공", "깃털 낚시대", "장난감 쥐", "사용자 이미지"],
            sizes: ["작게", "보통", "크게"],
            studioActions: ["세수하기", "꾹꾹이", "점프 덮치기", "야옹", "왼발 펀치", "오른발 펀치", "양발 펀치", "구르기", "신난 회전", "어질 꽈당", "낮잠 자기", "기지개 기상"],
            quickChips: ["세수", "꾹꾹이", "3연타"]
        )
    ]

    static var count: Int { all.count }

    static func get(_ id: Int) -> AppLocale {
        all[id >= 0 && id < all.count ? id : 0]
    }

    static func detect() -> Int {
        let preferred = Foundation.Locale.preferredLanguages.first ?? Foundation.Locale.current.identifier
        let lower = preferred.lowercased()
        if lower.hasPrefix("zh") {
            if lower.contains("hant") || lower.contains("tw") || lower.contains("hk") || lower.contains("mo") {
                return 1
            }
            return 0
        }
        if lower.hasPrefix("ja") { return 3 }
        if lower.hasPrefix("ko") { return 4 }
        return 2
    }

    static func verifyAll(coatCount: Int, actionCount: Int) throws {
        for i in 0..<all.count {
            let loc = all[i]
            if loc.trayText.isEmpty || loc.trayText.count > 63 {
                throw NSError(domain: "PawCursor.Locale", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid tray text for locale \(i)"])
            }
            if loc.coats.count != coatCount {
                throw NSError(domain: "PawCursor.Locale", code: 2, userInfo: [NSLocalizedDescriptionKey: "Coat label mismatch for locale \(i)"])
            }
            if loc.cursors.count != cursorToyCount {
                throw NSError(domain: "PawCursor.Locale", code: 3, userInfo: [NSLocalizedDescriptionKey: "Cursor label mismatch for locale \(i)"])
            }
            if loc.studioActions.count != actionCount {
                throw NSError(domain: "PawCursor.Locale", code: 4, userInfo: [NSLocalizedDescriptionKey: "Studio action mismatch for locale \(i)"])
            }
            if loc.sizes.count != 3 {
                throw NSError(domain: "PawCursor.Locale", code: 5, userInfo: [NSLocalizedDescriptionKey: "Size label mismatch for locale \(i)"])
            }
        }
    }
}
