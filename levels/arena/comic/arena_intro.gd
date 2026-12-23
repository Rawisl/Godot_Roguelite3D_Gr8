extends "res://levels/comic_intro.gd"


func _init() -> void:
    pages = [
        [preload("arena_1.png"), "Lời dẫn", "Suốt bao đời, người trong thành chỉ nghe tiếng chuông\nkhi chợ mở và lúc chiều buông."],
        [preload("arena_2.png"), "Lính gác", "Kéo chuông báo động! Ngoài bìa rừng…\nngười chết đang kéo về phía cổng thành!"],
        [preload("arena_3.png"), "Người lính", "Chỉ huy… bọn tôi đã hạ chúng rồi.\nVậy mà chúng cứ đứng dậy… hết lần này đến lần khác."],
        [preload("arena_4.png"), "Chỉ huy Cáo", "Sau cánh cổng này là nhà của chúng ta.\nChừng nào ta còn đứng đây, chúng sẽ không qua được."],
        [preload("arena_5.png"), "Chỉ huy Cáo", "Chúng tới từ cả ba hướng!\nVào vị trí! Giữ vững phòng tuyến!"],
    ]
    crop_offsets = [54, 0, 0, 72, 96]
