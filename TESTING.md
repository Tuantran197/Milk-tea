# Checklist test trước khi ra mắt

Cổng ra mắt trong bản thiết kế: **6 người chơi thử 30 phút không lỗi.**

## Chuẩn bị

- [ ] Game đã publish, bật **Enable Studio Access to API Services** (Game Settings → Security)
- [ ] Đã điền ID Game Pass và Developer Product vào `src/shared/Config/Products.luau`
- [ ] Game Settings → Places → Max Players = **6**
- [ ] Mở **View → Output** để xem lỗi đỏ và cảnh báo `[DataService]`, `[ShopService]`...

## Test 1 người (Studio, Play)

- [ ] Vào game được đưa tới lô, biển ghi "Quán của <tên>"
- [ ] Ly chạy tới quầy, ô vàng "Thu tiền" tăng; bước lên thì tiền vào ví
- [ ] Mua máy thứ 2 ở ô xanh; ô đỏ báo "Chưa đủ tiền"
- [ ] Nâng cấp máy (ô viền cam) tới cấp 5 thì ô biến mất
- [ ] Mua "Mở rộng quán" thì có tường, mái và mở ô máy trà trái cây
- [ ] Stop rồi Play lại: tiền, máy, cấp máy vẫn còn; có thông báo thu nhập offline nếu vắng hơn 1 phút
- [ ] Mua thử từng món trong cửa hàng (miễn phí trong Studio), kiểm tra đúng tác dụng ở README
- [ ] Rebirth (dùng "Rebirth ngay" cho nhanh): quán về xe đẩy, cột Rebirth tăng, thu nhập x1.5

## Test nhiều người (Test → Clients and Servers, 6 người)

- [ ] Mỗi người một lô khác nhau, không ai bị "Server đã đầy lô"
- [ ] Người này không mua được ô của lô người khác, không lấy được tiền ở ô thu tiền của lô khác
- [ ] Một người thoát: lô của họ trở về "Lô trống", máy và ly biến mất; người mới vào nhận lô đó
- [ ] Chơi liên tục 30 phút: không lỗi đỏ trong Output, không giật lag rõ rệt

## Test trên Roblox thật (sau khi publish, mời bạn bè)

- [ ] Dữ liệu còn sau khi thoát và vào server khác
- [ ] Mua bằng Robux thật một món rẻ nhất, kiểm tra đã nhận và chỉ nhận một lần
- [ ] Bảng xếp hạng giữa đường hiện tên sau khoảng 2 phút
