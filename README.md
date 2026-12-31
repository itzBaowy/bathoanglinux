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

## Mở bằng trình duyệt trên PC và điện thoại

Nếu đã cài game, **không chạy lại install.sh**. Bản bổ sung này giữ Chrome và TigerVNC Server trên VPS. PC và điện thoại dùng trình duyệt, không cần cài Viewer. Có thể mở đồng thời hai thiết bị để xem và điều khiển cùng một nhân vật.

1. Dùng IPv4 công khai cố định của VPS, không cần tên miền. Cho phép TCP **80** để Let's Encrypt xác minh IP, **8443** để truy cập HTTPS trong firewall của nhà cung cấp và firewall Ubuntu nếu đang bật. Giữ 5908 đóng với Internet. Cổng 80 phải rảnh cả lúc cài và lúc gia hạn. Bộ cài không thay đổi firewall hoặc dừng web server khác.
2. Trong thư mục repo trên VPS chạy

   ```bash
   git pull --ff-only
   sudo bash install-web.sh
   ```

   Nhập IPv4 của VPS và đọc lời nhắc về điều khoản Let's Encrypt. Trình cài dùng Certbot để lấy [chứng chỉ IP ngắn hạn](https://letsencrypt.org/2026/03/11/shorter-certs-certbot) và bật hẹn giờ gia hạn hai lần mỗi ngày. IP trong chứng chỉ là thông tin công khai. Cập nhật chứng chỉ có thể yêu cầu đăng nhập lại trang web.
3. Mở địa chỉ **`https://IP_VPS:8443`** được in ra trên PC hoặc điện thoại. Nếu trình duyệt báo lỗi chứng chỉ, kiểm tra IP và nhật ký gia hạn trước khi đăng nhập. Nhập mật khẩu web ngẫu nhiên do bộ cài in ra, sau đó nhập mật khẩu VNC đã đặt khi cài game. Hai mật khẩu này khác với mật khẩu tài khoản game.
4. Xoay ngang điện thoại để có màn hình rộng hơn. Chạm để bấm, mở thanh bên trái của noVNC và chọn biểu tượng bàn phím để gõ. Trong phần cài đặt noVNC, chọn **View only** nếu chỉ muốn xem. Khi mất mạng, bấm **Nối lại**.
5. **Đăng xuất web** kết thúc phiên trình duyệt hiện tại. Đóng tab vẫn giữ game và cookie đăng nhập web trong tối đa 12 giờ. Đăng xuất trên thiết bị dùng chung. Hai thiết bị cùng điều khiển một con trỏ.

### Tải lại game sau bảo trì

Khi màn hình VNC đã kết nối, bấm **Tải lại game** rồi xác nhận. Nút gửi [Shift+F5](https://support.google.com/chrome/answer/157179) qua [noVNC](https://novnc.com/noVNC/docs/API.html) để Chrome trên VPS bỏ qua bộ nhớ đệm khi tải lại trang. Cả PC và điện thoại cùng thấy thay đổi. Bạn có thể phải đăng nhập hoặc chọn lại nhân vật. Nút tạm khóa 5 giây sau mỗi lần gửi.

Nếu đang bật **View only**, tắt chế độ này trước. Nếu mất kết nối, dùng **Nối lại** để mở lại màn hình điều khiển. Khi Chrome hoặc trang game chặn phím tắt, có thể chạy `sudo bhl restart` qua SSH để mở lại toàn bộ phiên, kể cả máy chủ VNC.

| Lệnh trên VPS | Tác dụng |
|---|---|
| `sudo bhl web` | In địa chỉ, mật khẩu web và trạng thái. Không chia sẻ đầu ra. |
| `sudo bhl web-reset` | Đổi mật khẩu web, ngắt các phiên web đang mở |
| `sudo bhl web-off` | Tắt truy cập web, vẫn giữ game và lịch gia hạn |
| `sudo bhl web-on` | Bật lại web |
| `sudo journalctl -u bhl-web -u bhl-renew -n 40 --no-pager` | Xem nhật ký |
| `sudo systemctl list-timers bhl-renew.timer` | Kiểm tra lịch gia hạn |

Nếu UFW đang hoạt động, hai lệnh mở cổng là `sudo ufw allow 80/tcp` và `sudo ufw allow 8443/tcp`. Không cần bật mới UFW. Nếu cổng 80 đã được dùng hoặc nhà cung cấp chặn xác minh IP, giữ cách kết nối SSH bên dưới.

Bản web dùng [noVNC 1.7.0](https://github.com/novnc/noVNC/releases/tag/v1.7.0) có kiểm tra SHA256. Python và các thư viện trong `web/requirements.txt` chạy bằng môi trường riêng tại `/opt/bhl-web/venv`. Đã thử với HTTPS dùng chứng chỉ thử cục bộ, TigerVNC và cửa sổ xterm trên Ubuntu 24.04. Chrome máy tính và chế độ mô phỏng cảm ứng 390×844 cùng kết nối và gửi phím thành công. Đã thử sai mật khẩu, chặn truy cập chưa đăng nhập, kiểm tra Origin và đăng xuất. Chưa kiểm thử điện thoại vật lý, cấp chứng chỉ IP công khai hoặc gia hạn thực tế trên VPS.

### Dùng HTTPS trên cổng 443 thay cho 8443

Nếu máy đã cho phép TCP 443 và không có dịch vụ đang nghe trên cổng này, dùng `sudo bash install-web.sh IP_VPS 443` với địa chỉ IPv4 thực. Vẫn cần TCP 80 cho xác minh. Mở `https://IP_VPS` trên PC hoặc điện thoại. Chỉ dịch vụ web nhận thêm quyền gắn cổng thấp. Các lần chạy lại giữ lựa chọn 443. Muốn quay về 8443, xóa riêng `/etc/systemd/system/bhl-web.service.d/https-standard.conf`, chạy `sudo systemctl daemon-reload` rồi `sudo systemctl restart bhl-web`.

## Mở từ Windows bằng TigerVNC Viewer (tùy chọn)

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
