# Đế Chế Trà Sữa

Game tycoon nhiều người chơi trên Roblox: mỗi người nhận một lô đất, xây quán trà sữa từ một
xe đẩy thành chuỗi cửa hàng, và đua top giàu nhất server.

Code viết bằng Luau trong VS Code, [Rojo](https://rojo.space) đồng bộ vào Roblox Studio.

## Cài đặt lần đầu

1. Cài [Rokit](https://github.com/rojo-rbx/rokit), rồi trong thư mục repo chạy:
   ```sh
   rokit install
   ```
   Lệnh này cài đúng phiên bản Rojo, Selene, StyLua ghi trong `rokit.toml`.
2. Cài plugin Rojo cho Studio:
   ```sh
   rojo plugin install
   ```
3. Mở VS Code, cài các extension được gợi ý (Rojo, Luau LSP, StyLua, Selene).

## Chạy thử

1. Trong VS Code (hoặc terminal) chạy:
   ```sh
   rojo serve
   ```
2. Mở Roblox Studio, tạo place mới từ mẫu **Baseplate**, bấm nút **Rojo → Connect**.
3. Bấm **Play**. Bạn sẽ được đưa tới lô của mình, xe đẩy thả ly lên băng chuyền,
   ly tới quầy xanh thì tiền (góc trên bên trái) tăng lên.
4. Đủ tiền thì bước lên ô vuông xanh trước máy để mua. Ô đỏ là chưa đủ tiền.
   Máy đã mua thì ô đó có viền cam: bước lên để nâng cấp (tối đa cấp 5).
5. Đủ $250K thì bấm nút **Rebirth** dưới bảng tiền (có hỏi xác nhận).
6. Test nhiều người: tab **Test → Clients and Servers**, chọn 2 đến 6 người.

**Lưu dữ liệu trong Studio:** vào **Game Settings → Security**, bật
**Enable Studio Access to API Services** (game phải được publish lên Roblox trước, có thể để Private).
Nếu chưa bật, game vẫn chạy nhưng không lưu, Output sẽ có cảnh báo `[DataService]`.

Muốn xem nhanh toàn bộ máy mà không cần mua: trong `src/shared/Config/Settings.luau` đổi
`DebugUnlockAllMachines = true` (chỉ có tác dụng trong Studio, ngoài game thật luôn tắt).

## Cấu trúc code

```
default.project.json            cấu hình Rojo
src/
  server/                       -> ServerScriptService.Server
    Main.server.luau            khởi động server, lo người chơi vào/ra
    Services/
      DataService.luau          tiền, món đã mua; lưu DataStore, tự lưu mỗi 60 giây
      BuyPadService.luau        ô mua và nâng cấp máy, mua công trình
      RebirthService.luau       rebirth: xóa quán, tăng hệ số nhân tiền
      LeaderboardService.luau   bảng top 10 toàn game giữa đường (OrderedDataStore)
      PlotService.luau          gán lô đất, biển tên, đưa người chơi về lô
      PlotBuilder.luau          dựng lô tạm bằng Part (hoặc dùng lô tự dựng trong Studio)
      TycoonService.luau        máy pha (dropper), băng chuyền, quầy thu tiền
  client/                       -> StarterPlayerScripts.Client
    Main.client.luau            khởi động client
    Controllers/
      HudController.luau        số tiền, tiền mỗi giây
      ToastController.luau      thông báo ngắn (mua thành công, chưa đủ tiền...)
      RebirthController.luau    nút Rebirth và hộp xác nhận
  shared/                       -> ReplicatedStorage.Shared
    Config/Machines.luau        bảng giá và thu nhập 6 máy
    Config/Builds.luau          công trình mua được (tường, mái)
    Config/Purchases.luau       gộp máy + công trình thành danh sách món mua
    Config/Economy.luau         nâng cấp máy, rebirth
    Config/Plots.luau           bố cục lô và băng chuyền
    Config/Settings.luau        cài đặt chung, cờ debug
    Remotes.luau                khai báo RemoteEvent
    Format.luau                 định dạng số tiền ($12.5K, $3M)
```

Nguyên tắc: **server giữ toàn bộ tiền và quyền mua bán**, client chỉ hiển thị.

## Thay mô hình tạm bằng mô hình thật

Lô, máy và ly hiện là khối Part đơn giản để game chạy được ngay. Khi dựng mô hình thật trong Studio:

- **Máy:** đặt Model trong `ServerStorage/MachineModels`, tên trùng `id` trong `Config/Machines.luau`
  (`Cart`, `Classic`, `BlackPearl`, `FruitTea`, `CheeseFoam`, `GoldenBoba`). Model phải có một Part tên
  `DropPoint` (chỗ thả ly), và Pivot đặt trên mặt nền, ngay dưới tâm băng chuyền.
- **Lô:** đặt Model `Plot1` ... `Plot6` trong `Workspace/Plots`, mỗi Model có `Base`, `Conveyor`
  (trục X của Part chỉ hướng chạy), `Collector`, `Spawn`, `Sign` (có `TextLabel` tên `Label` bên trong)
  và Folder `Machines`. Thiếu phần nào thì code tự dựng lô tạm thay thế.
- **Công trình:** đặt Model trong `ServerStorage/BuildModels`, tên trùng `id` trong `Config/Builds.luau`
  (hiện có `Walls`), Pivot ở tâm mặt nền lô.

## Kiểm tra code

```sh
stylua src          # format code
selene src          # tìm lỗi
rojo build -o build.rbxl
```

## Lộ trình MVP

| Tuần | Nội dung | Trạng thái |
|---|---|---|
| 1 | Rojo và repo, lô đất, máy pha, băng chuyền | Đã xong |
| 2 | Nút mua, DataStore, HUD tiền | Đã xong |
| 3 | Nâng cấp máy, rebirth, bảng xếp hạng | Đã xong |
| 4 | Game Pass, Developer Product, test 6 người | |
| 5 | Icon, thumbnail, publish, quảng cáo thử | |
