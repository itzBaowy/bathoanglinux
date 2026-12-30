# Bát Hoang Linux

Treo một cửa sổ [Bát Hoang Lục](https://bathoangluc.online/play/) trên Ubuntu Server 24.04 x86_64 có systemd. Chrome dùng hồ sơ riêng, chạy ở 800×600 với âm thanh tắt. TigerVNC tạo màn hình ảo. Không cần cài desktop, Docker hay Bát Hoang Manager trên VPS.

## Cài trên VPS

Dùng tài khoản có sudo. Nếu chưa có Git, chạy `sudo apt-get update && sudo apt-get install -y git`.

```bash
git clone https://github.com/itzBaowy/bathoanglinux.git
cd bathoanglinux
sudo bash install.sh
```

Đặt mật khẩu VNC riêng, dùng 8 ký tự ngẫu nhiên, chọn **n** khi được hỏi mật khẩu chỉ xem. Trình cài tải Chrome Stable qua nguồn APT của Google nếu máy chưa có Chrome, cài TigerVNC và bật dịch vụ `bathoang.service`. Dịch vụ chạy dưới tài khoản tạm do systemd cấp. Hồ sơ được giữ trong `/var/lib/bathoang`, mật khẩu VNC nằm ở `/etc/bathoang/vnc`. Chỉ người quản trị VPS nên có quyền truy cập các tệp này.

## Mở từ Windows

1. Cài [TigerVNC Viewer](https://tigervnc.org/). Mở PowerShell và thay `ubuntu@IP_VPS` bằng tài khoản SSH của bạn. Nếu dùng cổng SSH khác, thêm `-p 2222` trước tên tài khoản và thay 2222 bằng cổng thực tế.

   ```powershell
   ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:5908:127.0.0.1:5908 ubuntu@IP_VPS
   ```

2. Giữ PowerShell mở. Trong TigerVNC Viewer nhập **`127.0.0.1::5908`** với hai dấu hai chấm, nhập mật khẩu VNC. VNC chỉ lắng nghe loopback. Giữ cổng 5908 đóng với Internet.
3. Đăng nhập game, chọn nhân vật, bật tự đánh và **Tiết kiệm pin** trong mục Treo máy. Đóng Viewer và nhấn Ctrl+C trong PowerShell khi xong. Dịch vụ vẫn chạy. Muốn xem lại thì lặp bước 1 và 2.
4. Khi đã vào game, thử `sudo bhl eco` trong một phiên SSH khác. Sau vài phút kiểm tra nhân vật, kết nối và bộ đếm trong game. Nếu bị chậm, dùng `sudo bhl normal`.

## Điều khiển trên VPS

| Lệnh | Tác dụng |
|---|---|
| `sudo bhl status` | Xem tiến trình, bộ nhớ và hạn mức CPU |
| `sudo bhl eco` | Giới hạn cả dịch vụ ở 50% một lõi, không khởi động lại Chrome |
| `sudo bhl normal` | Khôi phục mức 110% cho Chrome và màn hình ảo |
| `sudo bhl stop` | Dừng tới khi bật lại hoặc VPS khởi động lại |
| `sudo bhl start` | Mở lại |
| `sudo bhl restart` | Khởi động lại phiên, ngắt kết nối game |
| `sudo bhl passwd` | Đổi mật khẩu VNC và khởi động lại nếu đang chạy |
| `sudo bhl log` | Xem 40 dòng nhật ký gần nhất |

Chrome được ghim vào một CPU logic. Hạn mức eco đặt bằng systemd có hiệu lực tới khi đổi lại hoặc khởi động lại VPS. Khi Chrome hoặc màn hình ảo thoát, systemd thử mở lại sau 8 giây, giới hạn 5 lần khởi chạy trong 3 phút. Game có thể yêu cầu đăng nhập lại. Tool không tự nhập mật khẩu, kiểm tra nhân vật online hay phát hiện tab treo.

Để tắt tự mở khi khởi động, dùng `sudo systemctl disable --now bathoang.service`. Để cập nhật, chạy `git pull --ff-only` rồi `sudo bash install.sh` trong thư mục repo. Việc cập nhật khởi động lại phiên và giữ hồ sơ.

## Kết quả kiểm tra

Đã chạy trực tiếp `run.sh` với Chrome 159.0.8154.112 và TigerVNC 1.13.1 trên Ubuntu 24.04 x64 trong Docker, giới hạn 2 CPU và 2 GiB, không swap. Chrome dùng sandbox, không gắn GPU. Máy thử dùng Docker với seccomp nới riêng cho container để Chrome tạo namespace. VPS chạy trực tiếp không cần cấu hình Docker.

- Game thật hiện màn hình đăng nhập. Lần chạy đầu khoảng 2 phút 17 giây, bộ nhớ đỉnh của container xấp xỉ 1,02 GiB tính cả cache, không bị OOM. CPU lúc đăng nhập gần một lõi.
- Khi giới hạn container xuống 0,5 CPU, TigerVNC Viewer kết nối được, nhận chuột và phím. Đóng Viewer vẫn giữ nguyên tiến trình. Chạy lần hai bị khóa. Gửi SIGTERM cho script dừng cả hai tiến trình.
- ShellCheck và `systemd-analyze verify` đạt. Đã kiểm tra tải gói Chrome qua APT. Chưa thử systemd làm PID 1 trên VPS thật, SSH tới VPS của bạn hay mức tải khi nhân vật chiến đấu. Máy 2 GB còn phải dành RAM cho hệ điều hành.

Sau khi cài, kiểm tra bằng `sudo bhl status`, `free -h` và `sudo bhl log`. Nếu game chậm khi đông người, kiểm tra CPU và RAM trong lúc đó trước khi đổi cấu hình.
