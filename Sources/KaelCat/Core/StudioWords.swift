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
    var keys: [String] { split("左键/右键/中键/滚轮/静置/试表情/移动鼠标|左鍵/右鍵/中鍵/滾輪/靜置/試表情/移動滑鼠|Left click/Right click/Middle click/Wheel/Idle/Expression/Move mouse|左クリック/右クリック/中クリック/ホイール/待機/表情/マウス移動|왼쪽/오른쪽/가운데/휠/대기/표정/마우스 이동") }
    var pointer: String { T("指针|游標|Cursor|カーソル|포인터") }
    var normal: String { T("日常|日常|Normal|通常|기본") }
    var catHint: String { T("在这里点左键、右键或中键，试试拍爪|點左鍵、右鍵或中鍵，試試拍爪|Try a left, right or middle click for a swat.|左右と中クリックで猫パンチ|왼쪽, 오른쪽, 가운데 클릭으로 앞발 톡") }
    var quick: String { T("互动 0|互動 0|Play 0|遊び 0|놀이 0") }
    var missing: String { T("伙伴形象加载中，请稍候|夥伴形象載入中|Companion art loading|ネコのみ利用できます|캐릭터 파일 오류") }
    var oldHint: String { T("旧版还在运行，可在顶部点按接管|舊版執行中，按上方切換|Use the top button to exit the old app.|上のボタンで旧版を終了|위에서 이전 앱을 닫으세요") }
    var title: String { T("选择造型|選擇造型|Choose a look|スタイル|모습 선택") }
    var mouse: String { T("鼠标互动|滑鼠互動|Mouse controls|操作|마우스 동작") }
    var gestures: String { T("专属动作|專屬動作|More moves|ポーズ|특별한 동작") }
    var soundTip: String { T("每组伙伴单独记忆音量。全部静音不会更改各组音量。|各組分別記住音量。全部靜音不會變更音量。|Each group keeps its own volume, even when muted.|各グループの音量はミュート中も記憶されます。|그룹별로 음량을 기억합니다.") }
    var hideError: String { T("系统未能启用截图隐身|系統未能啟用截圖隱身|Capture exclusion unavailable|キャプチャ非表示は未対応です|캡처 숨김을 지원하지 않습니다") }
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
    var stageOnly: String { T("面板打开时，互动和音效只在左侧预览。|面板開啟時，互動和音效只在左側預覽。|Only the preview reacts while Studio is open.|パネル表示中はプレビューのみ反応します。|창이 열리면 미리보기만 반응합니다.") }
    var lostKey: String { T("快捷键被占用 · 请从菜单栏打开|快速鍵被佔用 · 請從選單列開啟|Hotkey busy · Use menu bar|メニューバーから開く|메뉴 막대에서 열기") }
    var saveError: String { T("设置未能保存|設定未能儲存|Could not save settings|保存に失敗|저장 실패") }
    var oldLive: String { T("旧版运行中 · 退出旧版后接管|舊版執行中 · 結束後接管|Legacy app active · switch over|旧版を終了して切替|기존 앱 닫고 전환") }
    var show: String { T("打开控制台|開啟控制台|Open Studio|パネルを開く|스튜디오 열기") }
    var hotkeyHint: String { T("Option + P 打开控制台，Esc 收起。点按菜单栏图标可切回上一位伙伴。|Option + P 開啟，Esc 收起。點按選單列圖示可切回上一位夥伴。|Option + P opens Studio. Esc hides it. Click the menu bar icon to switch back.|Option + P で開く、Esc で閉じる。メニューバーから前の仲間に戻せます。|Option + P로 열고 Esc로 닫습니다. 메뉴 막대에서 이전 친구로 전환할 수 있어요.") }

    func name(_ p: Partner) -> String {
        let coats = AppLocale.get(lang).coats
        return (p.id >= 0 && p.id < coats.count) ? coats[p.id] : (coats.first ?? "")
    }
}
