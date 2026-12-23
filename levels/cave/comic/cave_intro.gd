extends "res://levels/comic_intro.gd"


func _init() -> void:
    pages = [
        [preload("cave_1.png"), "Chỉ huy Cáo", "Ta cứ ngỡ những linh hồn ấy sẽ về nhà.\nNhưng họ lại dẫn chúng ta vào lòng núi."],
        [preload("cave_2.png"), "Chỉ huy Cáo", "Nhìn đôi tai trên bức phù điêu kìa…\nTổ tiên ta từng phong ấn thứ gì đó ở đây."],
        [preload("cave_3.png"), "Chỉ huy Cáo", "Ta nhận ra anh… Anh đã ngã xuống ở cổng thành.\nBao nhiêu người của ta còn mắc kẹt trong đá?"],
        [preload("cave_4.png"), "Lính trinh sát", "Chỉ huy! Đường hầm sập rồi!\nNhện đang bò lên từ vực. Cả thợ mỏ cũng sống dậy!"],
        [preload("cave_5.png"), "Chỉ huy Cáo", "Dựng trại ngay trên đường ray. Đóng cọc hai bên!\nCánh cổng kia đang mở… Ta sẽ tử thủ ở đây."],
    ]
    crop_offsets = [48, 65, 115, 52, 76]
