import Foundation
import CoreGraphics

extension Pocket {
    // The small picker cells use a baked neutral pose to avoid instantiating 40 animated bodies.
    enum Shelf {
        static let allFive = 40
        // IDs are stable artwork addresses, including two face plates. Only
        // the gallery order changes, so a saved ball or costume never shifts.
        static let count = 41
        static let classic = 0
        static let starEyes = 2
        static let toothSmile = 3
        static let sproutCount = 23

        static func isExpression(_ id: Int) -> Bool {
            return id == starEyes || id == toothSmile
        }

        static func character(_ id: Int) -> Int {
            return isExpression(id) ? classic : id
        }

        static func idAt(balls: Bool, position: Int) -> Int {
            precondition(position >= 0 && position < (balls ? 16 : sproutCount), "Shelf.idAt position out of range: \(position)")
            return balls ? Wardrobe.firstBall + position : (position < 2 ? position : position + 2)
        }

        static func indexOf(_ id: Int) -> Int {
            let c = character(id)
            return c >= Wardrobe.firstBall ? c - Wardrobe.firstBall : (c < 2 ? c : c - 2)
        }

        static let names: [String] = [
            "经典橙卜", "蓝色梦想倔强卜", "哇卜卜", "露齿橙卜", "K 歌之卜", "约翰蓝龙卜卜", "丘比粉龙卜卜",
            "蜂狂世界蜜蜂卜卜", "顽固追梦太空卜卜", "福气满满卜卜", "熊猫", "醒狮", "冬日出逃驯鹿", "奇迹圣诞老人",
            "心动姜至姜饼卜卜", "圣诞卜卜树", "雪人卜卜", "派对帽", "绅士礼帽", "牛仔棒球帽", "庆生蛋糕 · 2026",
            "蛋糕盲盒 · 皇冠橙卜", "蛋糕盲盒 · 倔强蓝卜", "兔兔与卜卜的纯真拥抱", "MOJO 糖葫芦",
            "兽球 · 怪兽", "冠球 · 冠佑", "信球 · 阿信", "玛球 · 玛莎", "石球 · 石头", "五球怪 · 信球示例",
            "5555 · 石球示例", "蓝恐龙", "棕恐龙", "棒棒棒球", "菠萝油", "知足球", "马不停蹄", "白马王子",
            "圣诞夜惊魂", "演唱会五球"
        ]

        static let labels: [String] = [
            "经典橙卜", "倔强蓝卜", "哇卜卜", "露齿橙卜", "K 歌之卜", "约翰蓝龙", "丘比粉龙",
            "蜜蜂", "太空", "福气满满", "熊猫", "醒狮", "驯鹿", "圣诞老人",
            "姜饼", "圣诞树", "雪人", "派对帽", "绅士礼帽", "棒球帽", "庆生蛋糕",
            "皇冠橙卜", "倔强蛋糕", "纯真拥抱", "糖葫芦",
            "兽球", "冠球", "信球", "玛球", "石球", "五球怪",
            "5555", "蓝恐龙", "棕恐龙", "棒棒棒球", "菠萝油", "知足球", "马不停蹄", "白马王子",
            "圣诞夜惊魂", "五球同台"
        ]

        private static let tints: [Int] = [
            0xf79342, 0x8195d9, 0xffaa43, 0xf39146, 0xe48141, 0x50a3e0, 0xee899d, 0xe8ac3e, 0x87a4bb, 0xe5694b,
            0x80849b, 0xe65647, 0xa96848, 0xeda16c, 0xc2864f, 0x30a588, 0x75a2b7, 0xffba58, 0x968598, 0x609bce,
            0xc87565, 0xf7bb50, 0x9a99d8, 0xc6ae86, 0x92ba76,
            0xef8866, 0x7db9ed, 0xe991b3, 0xf1c451, 0x8fcfa3, 0xea92b1, 0x90c8a5, 0x8dafdd, 0xc28d6e, 0xeb895b,
            0xffbc60, 0x738bb0, 0xb38166, 0xfb9aac, 0xdb7060, 0xc1a7d0
        ]

        private static var atlasBuffer: PixelBuffer?
        private static var atlasImage: CGImage?

        static func tone(_ id: Int) -> ARGBColor {
            return PenKit.c(tints[id])
        }

        private static func ensure() -> CGImage? {
            if let img = atlasImage { return img }
            let url = ResourceLoader.assetURL("Shelf.png")
            guard let buf = PixelBuffer.fromPNG(url: url) else {
                return nil
            }
            guard buf.width == 1440 && buf.height == 2304 else {
                return nil
            }
            atlasBuffer = buf
            atlasImage = buf.makeCGImage()
            return atlasImage
        }

        static func release() {
            atlasImage = nil
            atlasBuffer = nil
        }

        static func paintExpression(_ g: CGContext, plate: Int, x: Double, y: Double) {
            guard let atlas = ensure() else { return }
            // Crop just the printed face, without another body or a selection checkmark.
            let size: CGFloat = 24
            let target = CGRect(x: CGFloat(x) - size * 0.5, y: CGFloat(y) - size * 0.5, width: size, height: size)
            let cy: CGFloat = plate == starEyes ? 112 : 102
            let source = CGRect(x: CGFloat(plate) * 288 + (90 - 40) * 1.6, y: (cy - 40) * 1.6, width: 128, height: 128)
            g.saveGState()
            g.addEllipse(in: target)
            g.clip()
            g.drawImageTopLeft(atlas, from: source, to: target)
            g.restoreGState()
        }

        // scale specifies the extent of one square cell, centered on (x,y).
        static func paint(_ g: CGContext, id: Int, x: Double, y: Double, scale: Double) {
            precondition(id >= 0 && id < count, "Shelf.paint id out of range: \(id)")
            if scale <= 0 { return }
            guard let atlas = ensure() else { return }
            if id == allFive {
                for i in 0..<5 {
                    let s = Double(i - 2)
                    paint(g, id: 25 + i, x: x + s * scale * 0.722, y: y - s * s * scale * 0.035, scale: scale)
                }
                return
            }
            let dest = CGRect(x: x - scale * 0.5, y: y - scale * 0.5, width: scale, height: scale)
            let src = CGRect(x: CGFloat((id % 5) * 288), y: CGFloat((id / 5) * 288), width: 288, height: 288)
            g.drawImageTopLeft(atlas, from: src, to: dest)
        }
    }
}
