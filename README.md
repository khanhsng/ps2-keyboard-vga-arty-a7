# PS/2 keyboard điều khiển game trên VGA

Đề tài Thực tập cơ sở 2 xây dựng một trò chơi đơn giản bằng VHDL trên FPGA Digilent Arty A7-35T. Người chơi dùng bàn phím PS/2 để điều khiển nhân vật màu vàng di chuyển, cúi hoặc nhảy. Hình ảnh được xuất qua Pmod VGA ở độ phân giải 640 × 480.

## Thiết bị và công cụ

- **Bo FPGA:** Digilent Arty A7-35T (`xc7a35ticsg324-1L`), xung nhịp 100 MHz.
- **Đầu vào:** Bàn phím PS/2 nối qua mô-đun chuyển mức BSS138.
- **Đầu ra:** Pmod VGA RGB444, cáp VGA và màn hình.
- **Môi trường:** Vivado 2022.2, VHDL-93 và XSim.

## Cách điều khiển

| Phím | Thao tác |
|---|---|
| A / D | Di chuyển trái / phải |
| S | Cúi thấp |
| Space | Nhảy thường |
| W | Nhảy cao |
| W + D | Nhảy sang phải |
| BTN0 trên bo | Đưa nhân vật và vật cản về vị trí ban đầu |

## Các tệp trong kho

| Tệp | Chức năng |
|---|---|
| `game_top.vhd` | Mô-đun đỉnh, xử lý chuyển động và chọn màu điểm ảnh. |
| `ps2_rx.vhd` | Thu khung PS/2, lọc xung CLK và kiểm tra parity. |
| `key_decoder.vhd` | Giải mã thao tác nhấn và nhả phím theo Scan Code Set 2. |
| `vga_sync.vhd` | Tạo tọa độ quét và hai tín hiệu HSYNC, VSYNC. |
| `tb_game_top.vhd` | Testbench kiểm tra tín hiệu VGA và phản hồi của hệ thống khi nhận mã phím. |
| `ps2_hw_test.vhd` | Theo dõi tín hiệu PS/2 bằng LED để kiểm tra dây nối. |
| `pins.xdc` | Gán chân I/O và khai báo xung nhịp 100 MHz. |

## Mô phỏng và nạp lên bo

1. Tạo **RTL Project** trong Vivado 2022.2 và chọn linh kiện `xc7a35ticsg324-1L`.
2. Thêm các tệp thiết kế VHDL, đặt `game_top` làm mô-đun đỉnh và thêm `pins.xdc` vào **Constraints**.
3. Thêm `tb_game_top.vhd` vào **Simulation Sources**. Chọn `tb_game_top` làm mô-đun mô phỏng, sau đó chạy **Run Behavioral Simulation** trong 85 ms.
4. Chạy **Synthesis → Implementation → Generate Bitstream**, rồi nạp `game_top.bit` qua **Hardware Manager**.
5. Nối CLK và DATA của bàn phím qua BSS138 đến JA1 và JA2. Cắm Pmod VGA vào JB và JC rồi nối cáp đến màn hình.

## Kết quả

Trong lần mô phỏng 85 ms, testbench kiểm tra chu kỳ HSYNC và VSYNC, trạng thái phím và số điểm ảnh của nhân vật qua năm khung hình. Thiết kế sau triển khai sử dụng **200 LUT** và **116 thanh ghi**. Báo cáo định thời ghi **WNS = 3,915 ns** và **WHS = 0,128 ns** cho các đường đã được ràng buộc.

Trên bo thực tế, nhân vật cúi khi giữ **S**, nhảy tại chỗ khi nhấn **W** và nhảy sang phải khi nhấn **W + D**.

Video kết quả thực nghiệm: https://drive.google.com/drive/folders/1EIJEJI1HEh1ypMoFKQp2d3USlkhV50N_?usp=drive_link
