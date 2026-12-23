extends "res://levels/comic_intro.gd"


func _init() -> void:
    pages = [
        [preload("dark_1.png"), "Vua Rỗng", "Một nghìn năm…\nCuối cùng cũng có kẻ phá phong ấn cho ta."],
        [preload("dark_2.png"), "Lời dẫn", "Bóng tối tràn khỏi hang, nuốt chửng rừng cây và thành lũy.\nSáng hôm sau, mặt trời không mọc."],
        [preload("dark_3.png"), "Chỉ huy Cáo", "Ta đập vỡ tinh thể vì nghe thấy họ gọi…\nTa chỉ muốn cứu họ thôi mà."],
        [preload("dark_4.png"), "Người lính", "Chỉ huy, còn nhớ lời hứa trước cổng thành chứ?\nĐứng lên đi. Bọn tôi vẫn ở đây."],
        [preload("dark_5.png"), "Chỉ huy Cáo", "Mảnh đá cuối cùng… ấm quá.\nHóa ra mọi người vẫn cùng ta giữ lửa."],
        [preload("dark_6.png"), "Chỉ huy Cáo", "Chừng nào ta còn đứng đây, ngọn lửa này sẽ còn cháy.\nCứ để bóng tối đến đây!"],
    ]
    crop_offsets = [120, 45, 112, 26, 90, 99]
