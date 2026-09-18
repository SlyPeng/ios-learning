import SwiftData
import Foundation

@Model
final class Dish {
    @Attribute(.unique) var id: UUID
    var name: String
    var flavor: String
    var spice: Int
    var minutes: Int
    var ingredients: String
    var method: String
    var artwork: Int
    var position: Int
    @Attribute(.externalStorage) var photo: Data?

    init(name: String, flavor: String, spice: Int, minutes: Int, ingredients: String, method: String, artwork: Int, position: Int, photo: Data? = nil) {
        id = UUID()
        self.name = name
        self.flavor = flavor
        self.spice = spice
        self.minutes = minutes
        self.ingredients = ingredients
        self.method = method
        self.artwork = artwork
        self.position = position
        self.photo = photo
    }

    var ingredientLines: [String] { ingredients.split(separator: "\n").map(String.init) }
    var steps: [String] { method.split(separator: "\n").map(String.init) }
    var spiceName: String { ["不辣", "微辣", "中辣", "香辣", "很辣"][min(max(spice, 0), 4)] }

    static func examples() -> [Dish] {
        [
            Dish(name: "宫保鸡丁", flavor: "鲜香 · 微酸回甜", spice: 2, minutes: 25, ingredients: "鸡胸肉 300 克\n熟花生米 50 克\n干辣椒、葱段适量\n生抽、醋、糖、淀粉适量", method: "鸡肉切丁，用生抽和少量淀粉腌制。\n调匀生抽、醋、糖和少量清水作为料汁。\n热锅炒香辣椒和葱段，加入鸡丁炒至熟透。\n倒入料汁收浓，最后加入花生米翻匀。", artwork: 0, position: 0),
            Dish(name: "番茄炒蛋", flavor: "酸甜 · 柔嫩", spice: 0, minutes: 15, ingredients: "番茄 2 个\n鸡蛋 3 个\n小葱适量\n盐、糖、食用油适量", method: "番茄切块，鸡蛋打散。\n热油炒熟鸡蛋，盛出备用。\n炒软番茄，加入少量盐和糖。\n倒回鸡蛋翻匀，撒上葱花。", artwork: 1, position: 1),
            Dish(name: "麻婆豆腐", flavor: "麻辣 · 浓郁", spice: 3, minutes: 20, ingredients: "嫩豆腐 1 块\n肉末 100 克\n豆瓣酱 1 勺\n花椒粉、蒜末、葱花适量", method: "豆腐切块，放入淡盐水中焯一下。\n炒熟肉末，加入蒜末和豆瓣酱炒出香味。\n加入清水和豆腐，小火煮入味。\n用少量水淀粉勾芡，撒花椒粉和葱花。", artwork: 2, position: 2),
            Dish(name: "红烧肉", flavor: "咸甜 · 软糯", spice: 0, minutes: 70, ingredients: "五花肉 500 克\n姜片、葱段适量\n冰糖 15 克\n生抽、老抽、八角适量", method: "五花肉切块，冷水入锅焯洗干净。\n煸炒肉块至表面金黄，加入冰糖炒匀。\n加入葱姜、八角和酱油，倒入热水。\n小火炖至肉软熟透，最后收浓汤汁。", artwork: 3, position: 3),
            Dish(name: "香菇西兰花", flavor: "清鲜 · 蒜香", spice: 0, minutes: 15, ingredients: "西兰花 1 颗\n鲜香菇 6 朵\n蒜 3 瓣\n盐、生抽适量", method: "西兰花切小朵洗净，香菇切片。\n将西兰花焯水后沥干。\n炒香蒜末，加入香菇炒至软熟。\n放入西兰花和调料，翻炒均匀。", artwork: 4, position: 4),
            Dish(name: "蒜香鲜虾", flavor: "蒜香 · 鲜甜", spice: 1, minutes: 20, ingredients: "鲜虾 350 克\n蒜 5 瓣\n黄油 15 克\n黑胡椒、盐、欧芹适量", method: "鲜虾去虾线，洗净擦干。\n融化黄油，放入蒜末炒出香味。\n加入鲜虾煎炒至肉质不透明且熟透。\n撒盐、黑胡椒和欧芹，翻匀出锅。", artwork: 5, position: 5),
            Dish(name: "青椒牛肉", flavor: "鲜香 · 爽口", spice: 1, minutes: 25, ingredients: "牛肉 300 克\n青椒 2 个\n姜蒜适量\n生抽、淀粉、蚝油适量", method: "牛肉逆纹切片，用生抽和淀粉腌制。\n青椒去籽切块，姜蒜切片。\n将牛肉炒熟后盛出。\n炒香姜蒜和青椒，倒回牛肉，加蚝油翻匀。", artwork: 6, position: 6),
            Dish(name: "鲜肉小馄饨", flavor: "清鲜 · 温润", spice: 0, minutes: 30, ingredients: "馄饨皮 20 张\n猪肉末 150 克\n葱姜水适量\n紫菜、虾皮、生抽适量", method: "肉末加葱姜水和生抽搅匀。\n将肉馅包入馄饨皮并捏紧。\n水开后下馄饨，煮至馅料熟透。\n碗中放紫菜、虾皮和生抽，冲入热汤，盛入馄饨。", artwork: 7, position: 7),
            Dish(name: "缤纷蛋炒饭", flavor: "咸鲜 · 粒粒分明", spice: 0, minutes: 15, ingredients: "熟米饭 1 碗\n鸡蛋 2 个\n豌豆、胡萝卜丁适量\n盐、葱花适量", method: "将豌豆和胡萝卜丁煮熟沥干。\n鸡蛋打散，下锅炒至凝固。\n放入妥善冷藏的熟米饭，炒散并充分加热。\n加入蔬菜、盐和葱花，翻炒均匀。", artwork: 8, position: 8)
        ]
    }
}
