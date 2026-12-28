import Foundation

final class Words {
    private let lang: Int

    init(_ langId: Int) {
        self.lang = (langId >= 0 && langId < AppLocale.count) ? langId : 0
    }

    private func T(_ text: String) -> String {
        let parts = text.split(separator: "|", omittingEmptySubsequences: false)
        guard !parts.isEmpty else { return "" }
        guard lang >= 0 && lang < parts.count else { return String(parts.last!) }
        return String(parts[lang])
    }

    func split(_ list: String) -> [String] {
        T(list).split(separator: "/", omittingEmptySubsequences: false).map(String.init)
    }

    var partners: String { T("伙伴|夥伴|Partners|仲間|친구") }
    var actions: String { T("动作|動作|Actions|アクション|동작") }
    var settings: String { T("设置|設定|Settings|設定|설정") }
    var families: [String] { split("猫咪与小熊猫/卜卜/五球/双宠|貓咪與小貓熊/卜卜/五球/雙寵|Cats & Panda/Bubu/Balls/Duo|猫とレッサーパンダ/ブブ/ボール/ペア|고양이와 레서판다/부부/다섯 공/듀오") }
    var scenes: [String] { split("跟随/左上/右上/左下/右下/自由定位|跟隨/左上/右上/左下/右下/自由定位|Follow/Top left/Top right/Bottom left/Bottom right/Place freely|追従/左上/右上/左下/右下/自由配置|따라가기/왼쪽 위/오른쪽 위/왼쪽 아래/오른쪽 아래/직접 배치") }
    var moves: [String] { split("弹跳/比心/翻滚/应援/波浪/打盹/哇卜卜/露齿/追逐/并排休息|彈跳/比心/翻滾/應援/波浪/打盹/哇卜卜/露齒/追逐/並排休息|Bounce/Hearts/Roll/Cheer/Wave/Nap/Star eyes/Grin/Chase/Settle|ジャンプ/ハート/ころがる/応援/ウェーブ/お昼寝/星の目/にっこり/追いかける/ひと休み|점프/하트/구르기/응원/웨이브/낮잠/별 눈/활짝 웃기/추격/휴식") }
    var keys: [String] { split("左键/右键/中键/滚轮/静置/试表情/移动鼠标|左鍵/右鍵/中鍵/滾輪/靜置/試表情/移動滑鼠|Left click/Right click/Middle click/Wheel/Idle/Expression/Move mouse|左クリック/右クリック/中クリック/ホイール/待機/表情/マウス移動|왼쪽/오른쪽/가운데/휠/대기/표정/마우스 이동") }
    var pointer: String { T("指针|游標|Cursor|カーソル|포인터") }
    var normal: String { T("日常|日常|Normal|通常|기본") }
    var catHint: String { T("在这里点左键、右键或中键，试试拍爪|點左鍵、右鍵或中鍵，試試拍爪|Try a left, right or middle click for a swat.|左右と中クリックで猫パンチ|왼쪽, 오른쪽, 가운데 클릭으로 앞발 톡") }
    var quick: String { T("互动 0|互動 0|Play 0|遊び 0|놀이 0") }
    var missing: String { T("公仔资源无法读取，已保留猫咪模式|公仔資源無法讀取|Figure art unavailable · Cat mode|ネコのみ利用できます|캐릭터 파일 오류") }
    var oldHint: String { T("旧版还在运行，可在顶部点按接管|舊版執行中，按上方切換|Use the top button to exit the old app.|上のボタンで旧版を終了|위에서 이전 앱을 닫으세요") }
    var allFive: String { T("五球同台|五球同台|All five|五人組|다섯 친구") }
    var title: String { T("选择造型|選擇造型|Choose a look|スタイル|모습 선택") }
    var mouse: String { T("鼠标互动|滑鼠互動|Mouse controls|操作|마우스 동작") }
    var gestures: String { T("专属动作|專屬動作|More moves|ポーズ|특별한 동작") }
    var soundTip: String { T("每组伙伴单独记忆音量。全部静音不会更改各组音量。|各組分別記住音量。全部靜音不會變更音量。|Each group keeps its own volume, even when muted.|各グループの音量はミュート中も記憶されます。|그룹별로 음량을 기억합니다.") }
    var hideError: String { T("系统未能启用截图隐身|系統未能啟用截圖隱身|Capture exclusion unavailable|キャプチャ非表示は未対応です|캡처 숨김을 지원하지 않습니다") }
    var duetNotes: [String] { split("卜卜弹跳，小猫轻拍/卜卜比心，小猫歪头/卜卜应援，小猫抬头/卜卜翻滚，小猫注视|卜卜彈跳，小貓拍爪/卜卜比心，小貓歪頭/卜卜應援，小貓抬頭/卜卜翻滾，小貓注視|Bounce and swat/Heart and head tilt/Cheer and look up/Roll and watch|ジャンプと猫パンチ/ハートと首かしげ/応援と見上げ/回転と見守り|점프와 앞발/하트와 갸웃/응원과 올려보기/구르기와 바라보기") }
    var live: String { T("桌面伙伴|桌面夥伴|On desktop|デスクトップ|데스크톱") }
    var switchBack: String { T("切回|切回|Back to|戻す|복귀") }
    var preview: String { T("互动预览|互動預覽|Live preview|プレビュー|미리보기") }
    var select: String { T("换到桌面|換到桌面|Use on desktop|デスクトップに適用|데스크톱에 적용") }
    var close: String { T("收起到菜单栏|收起到選單列|Hide to menu bar|メニューバーにしまう|메뉴 막대로 숨기기") }
    var label: String { T("体型|體型|Size|サイズ|크기") }
    var place: String { T("位置|位置|Position|配置|위치") }
    var fixed: String { T("固定|固定|Pin|固定|고정") }
    var positionTip: String { T("选好角落，或把鼠标移到目标位置按 F2。|選好角落，或把滑鼠移到目標位置按 F2。|Pick a corner or point anywhere and press F2.|四隅を選ぶか、置きたい位置で F2 を押します。|모서리를 선택하거나 원하는 곳에서 F2를 누르세요.") }
    var applied: String { T("收起后继续陪伴|收起後繼續陪伴|Resumes when closed|閉じると再開|창을 닫으면 다시 시작") }
    var pending: String { T("试选中 · 桌面未更换|試選中 · 桌面未更換|Preview only|お試し中|미리보는 중") }
    var pause: String { T("暂停|暫停|Pause|一時停止|일시정지") }
    var resume: String { T("继续|繼續|Resume|再開|재개") }
    var paused: String { T("桌面已暂停|桌面已暫停|Desktop paused|一時停止中|일시정지 중") }
    var audio: String { T("伙伴音量|夥伴音量|Partner volume|音量|친구 음량") }
    var muteAll: String { T("全部静音|全部靜音|Mute all|すべて消音|전체 음소거") }
    var soundOn: String { T("恢复声音|恢復聲音|Unmute|消音を解除|음소거 해제") }
    var privacy: String { T("截图 / 录屏时隐藏伙伴|截圖或錄影時隱藏夥伴|Hide companions in screen captures|キャプチャから隠す|화면 캡처 시 숨기기") }
    var catCursor: String { T("猫咪和小熊猫都能玩指针玩具|貓咪和小貓熊都能玩游標玩具|Toys work with cats and the red panda.|おもちゃは猫とレッサーパンダ用です。|고양이와 레서판다 전용 장난감입니다.") }
    var chirp: String { T("啾一声|啾一聲|Chirp|キュッ|짹짹") }
    var help: String { T("左键弹跳 · 右键比心 · 滚轮翻滚|左鍵彈跳 · 右鍵比心 · 滾輪翻滾|Left to bounce · Right for hearts · Scroll to roll|左でジャンプ・右でハート・ホイールで回転|왼쪽 점프 · 오른쪽 하트 · 휠 구르기") }
    var pairTitle: String { T("暹罗猫 × 经典橙卜|暹羅貓 × 經典橙卜|Siamese × Bubu|シャム × ブブ|샴 × 부부") }
    var pairInfo: String { T("卜卜先跳，小猫再追|卜卜先跳，小貓再追|Bubu hops, the kitten follows|ブブを追いかけるネコ|부부를 따라가는 고양이") }
    var pairClose: String { T("停稳了再坐下，折返时从猫咪头顶跃过。|停穩再坐下，折返時躍過貓咪。|A gentle stop, then a hop over the kitten.|止まって座り、折り返しでジャンプ。|멈춰서 앉고 돌아설 때 뛰어넘어요.") }
    var pairTip: String { T("在舞台上左右移动鼠标，或点「追逐」试试。|在舞台上左右移動滑鼠，或按「追逐」試試。|Move across the stage or try Chase.|舞台でマウスを動かしてみよう。|미리보기 안에서 포인터를 움직여 보세요.") }
    var groupTip: String { T("中键让五球朝鼠标方向接力起跳|中鍵讓五球朝滑鼠方向接力起跳|Middle click for a wave toward the pointer|中クリックでウェーブ|가운데 클릭으로 웨이브") }
    var stageOnly: String { T("面板打开时，互动和音效只在左侧预览。|面板開啟時，互動和音效只在左側預覽。|Only the preview reacts while Studio is open.|パネル表示中はプレビューのみ反応します。|창이 열리면 미리보기만 반응합니다.") }
    var lostKey: String { T("快捷键被占用 · 请从菜单栏打开|快速鍵被佔用 · 請從選單列開啟|Hotkey busy · Use menu bar|メニューバーから開く|메뉴 막대에서 열기") }
    var saveError: String { T("设置未能保存|設定未能儲存|Could not save settings|保存に失敗|저장 실패") }
    var oldLive: String { T("旧版运行中 · 退出旧版后接管|舊版執行中 · 結束後接管|Legacy app active · switch over|旧版を終了して切替|기존 앱 닫고 전환") }
    var show: String { T("打开控制台|開啟控制台|Open Studio|パネルを開く|스튜디오 열기") }
    var hotkeyHint: String { T("Option + P 打开控制台，Esc 收起。点按菜单栏图标可切回上一位伙伴。|Option + P 開啟，Esc 收起。點按選單列圖示可切回上一位夥伴。|Option + P opens Studio. Esc hides it. Click the menu bar icon to switch back.|Option + P で開く、Esc で閉じる。メニューバーから前の仲間に戻せます。|Option + P로 열고 Esc로 닫습니다. 메뉴 막대에서 이전 친구로 전환할 수 있어요.") }

    // All 41 figure labels across 5 languages (index 0 matches Pocket.Shelf.Labels)
    static let localLabels: [[String]] = [
        [
            "经典橙卜", "倔强蓝卜", "哇卜卜", "露齿橙卜", "K 歌之卜",
            "约翰蓝龙", "丘比粉龙", "蜜蜂", "太空", "福气满满",
            "熊猫", "醒狮", "驯鹿", "圣诞老人", "姜饼",
            "圣诞树", "雪人", "派对帽", "绅士礼帽", "棒球帽",
            "庆生蛋糕", "皇冠橙卜", "倔强蛋糕", "纯真拥抱", "糖葫芦",
            "兽球", "冠球", "信球", "玛球", "石球",
            "五球怪", "5555", "蓝恐龙", "棕恐龙", "棒棒棒球",
            "菠萝油", "知足球", "马不停蹄", "白马王子", "圣诞夜惊魂",
            "五球同台"
        ],
        "經典橙卜/倔強藍卜/哇卜卜/露齒橙卜/K 歌之卜/約翰藍龍/丘比粉龍/蜜蜂/太空/福氣滿滿/熊貓/醒獅/馴鹿/聖誕老人/薑餅/聖誕樹/雪人/派對帽/紳士禮帽/棒球帽/慶生蛋糕/皇冠橙卜/倔強蛋糕/純真擁抱/糖葫蘆/獸球/冠球/信球/瑪球/石球/五球怪/5555/藍恐龍/棕恐龍/棒棒棒球/菠蘿油/知足球/馬不停蹄/白馬王子/聖誕夜驚魂/五球同台".split(separator: "/").map(String.init),
        "Bubu/Blue Bubu/Wow/Grin/Karaoke/Blue Dino/Pink Dino/Bee/Space/Lucky/Panda/Lion/Reindeer/Santa/Gingerbread/Tree/Snowman/Party/Top hat/Cap/Birthday/Crown/Blue cake/Hug/Candy/Monster/Guan/Ashin/Masa/Stone/Monster/5555/Blue Dino/Brown Dino/Baseball/Bun/Football/Pony/Prince/Halloween/All five".split(separator: "/").map(String.init),
        "オレンジ/ブルー/星の目/笑顔/カラオケ/青い竜/ピンクの竜/ミツバチ/宇宙/福/パンダ/獅子舞/トナカイ/サンタ/ジンジャー/ツリー/雪だるま/パーティー/シルク帽/キャップ/誕生日/王冠/青いケーキ/ハグ/フルーツ/モンスター/グァン/シン/マサ/ストーン/怪獣/5555/青い恐竜/茶色の恐竜/野球/パン/サッカー/馬/王子/ハロウィン/五人組".split(separator: "/").map(String.init),
        "주황 부부/파랑 부부/별 눈/웃음/노래방/파란 용/분홍 용/꿀벌/우주/행운/판다/사자/순록/산타/진저브레드/트리/눈사람/파티/신사 모자/야구 모자/생일/왕관/파란 케이크/포옹/탕후루/비스트/관/신/마사/스톤/몬스터/5555/파란 공룡/갈색 공룡/야구/빵/축구/조랑말/왕자/핼러윈/다섯 친구".split(separator: "/").map(String.init)
    ]

    func name(_ p: Partner) -> String {
        let coats = AppLocale.get(lang).coats
        if p.kind == Partner.cat {
            return (p.id >= 0 && p.id < coats.count) ? coats[p.id] : (coats.first ?? "")
        }
        if p.isDuo { return pairTitle }
        guard lang >= 0 && lang < Words.localLabels.count else { return "" }
        let labels = Words.localLabels[lang]
        return (p.id >= 0 && p.id < labels.count) ? labels[p.id] : ""
    }
}
