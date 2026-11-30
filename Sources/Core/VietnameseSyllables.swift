// Common Vietnamese syllables, most frequent first. Simple prediction completes the
// syllable being typed from this list, so "ch" offers chỉ, chào, chưa rather than
// only the phrases the contextual table happens to hold. Every entry is one real
// syllable in standard spelling (NFC); rank sets the weight.
enum VietnameseSyllables {
    static let byFrequency: [String] = """
        không có là và của được tôi một người này cho những các với đã để ra khi đến nhiều thì
        cũng như làm năm nhà về sẽ từ lại phải đi nói ở nên bị theo đó còn mà vào ngày nhưng
        việc chỉ rằng lên thể anh em chúng ta họ mình bạn nó ông bà cô chị con sau rất đây nào
        sự hơn gì đang trên vì đều cùng thời biết muốn thấy cần nếu chưa mới trước hay thế nhau
        quá điều lúc mỗi hết qua tại vẫn tự bằng nhất đầu chính nước tiếng chào ai sao vậy rồi
        thôi luôn đúng học thành động công hội quan phát triển kinh tế dân xã giờ tay mắt đời
        sống tình yêu thương ăn uống ngủ chơi xem nghe nhìn đọc viết hỏi trả lời gọi gặp đợi chờ
        mua bán tiền giá ngon đẹp tốt xấu lớn nhỏ cao thấp dài ngắn cũ nhanh chậm vui buồn khỏe
        mệt đau ốm nóng lạnh ấm mát xa gần trái giữa ngoài cạnh dưới cảm ơn xin lỗi vâng dạ ừ
        nhé nha à ạ ơi đâu bao thật nữa đấy kia ấy chứ thử nhỉ hả chắc lắm hơi khá cực chuyện
        chạy chọn chủ chất chung chiến chuyển chú cháu chồng chiều chín chiếc chân chữ chương
        chi chế chia chuẩn chạm chặt chẳng chăm chắn chép chấp chợ chùa chuông chút chuối giúp
        giữ gia giao giải giáo giới giống gian giấy giỏi giàu giận giường già giây gió gửi gốc
        gỗ gái gạo gà gấp gương ghét ghế ghi khác khách khó khoảng khu khiến khỏi khí khoa khả
        khởi khóc khen khéo khổ khung khẩu khắc khăn khô khát khuya ngay nghĩ nghiệp nguyên ngôn
        nghề nghiên ngành ngân ngọt ngồi ngựa ngực ngã ngoại ngọc ngừng nghỉ nghị nghìn ngàn
        ngược ngẫu nhận nhớ nhiên nhiệm nhóm nhân nhập nhật nhu nhẹ nhằm nhạc nhiệt nhắc nhấn
        nhảy thực thêm thường thông thích thay thiết thuộc thức thu thủ thư thuật thi thắng thua
        thiếu thẳng thảo thận thần thói thuê thuốc thơ thịt thăm thân trong trường trình trung
        trở trọng trời trẻ tranh trị trà trăm truyện truyền trận trừ trứng trưa trắng tạo tin
        tính tổ tới tìm tiếp tiêu tiến tập tham tháng tâm tên tác tuổi tuần tương tức tối tờ tóc
        tượng tỉnh tục tổng tư tùy quốc quyết quyền quả quản quen quên quần quay quà quý quanh
        phần phương phố phòng phía phép phim phụ phục phạm pháp phân phí phong phổ phút phở vấn
        vừa vụ văn vật vợ vị vượt vườn vàng vai vẽ vé vỏ vòng vững xuống xong xảy xử xe xanh
        xuất xây xác xưa xuân xinh xếp xóa sử sinh sức sáng sách số sớm sạch sai sân sắp sóng sợ
        suy sữa sơ súng rõ riêng rộng rơi rẻ rau rửa rượu ruột rừng lần lý lượng lựa lâu lạ lấy
        lao lòng lực lớp lá lửa lễ lo đất đặc định đối đổi đơn đầy đường đêm đen đỏ đông đủ đồ
        đứng đôi đặt đánh mặt mạnh mất mẹ mười mưa mùa máy mở màu mạng mời môi mũi miệng nơi nội
        nam nữ nắng nặng nét núi nợ hiện hình hợp hạn hàng hoạt hệ hiểu hôm hai hoa hát hẹn
        hướng hồi bên bởi bài bắt bộ bản bố bàn bước bỏ bình bụng bay bóng bếp bữa bánh béo cách
        cả câu cái cơ cứ cuộc cửa cười cây cơm cấp cổ cuối ít im ưu ý ước ảnh âm dùng dụng dễ dự
        dịch dạy dầu duy dù dòng dần dẫn dừng dọn dữ dặn dịp dao dây dép đình điện đề đoạn điểm
        đội đại độ địa đoàn đỡ đảm đảng đá đũa đùa đẩy đắt đóng đốt đợt đứa kế kết kiểm kiến kỳ
        kỹ kể kéo kêu kính kim kịp kẹo hoàn hành hãy hộ hồ hè hoặc hạnh hiệu hy hỗ hứa họp hỏng
        hút lĩnh luật lương lịch liên lợi lãnh luận mặc mục mẫu mức minh mong mang miền mềm mẹo
        nông nghĩa ngữ ngoan nhờ nấu nằm nuôi nhắn ứng ổn yên yếu y uy ưa biến biển bệnh bảo bác
        bắc báo bận bạc buổi bốn cấu cục cụ cầu cuốn cứu cố phẩm quy quân sản sở suất sáu bảy
        tám tài tố toàn tuy từng vận viên vùng xét
        """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
}
