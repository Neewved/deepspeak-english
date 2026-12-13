# DeepSpeak

Ứng dụng Flutter học tiếng Anh theo cách học sâu: nghe nhiều lần, trả lời mini-story bằng giọng nói, nhại giọng, nghe chép và ôn lặp ngắt quãng.
Nội dung bài học là bài viết mới (không dùng tài liệu có bản quyền của Effortless English).

- Chấm đọc: so từng từ với bài gốc, tô màu đúng / gần đúng / sai / thiếu, tính độ chính xác và tốc độ nói (từ/phút).
- Chấm nghe: nghe chép (gõ hoặc nói lại), tự tăng giảm tốc độ nghe, ước tính tốc độ nghe hiểu.
- Mini-story: hỏi đáp liên tục, kiểm tra ý trả lời, đo thời gian phản xạ.
- Ôn tập: thẻ cụm từ và từ phát âm sai theo lịch lặp ngắt quãng.

Chạy thử: `flutter pub get && flutter test && flutter run`.
Bài học sinh từ `tool/build_lessons.py` ra `assets/lessons.json`.

## Nhập bài nghe của bạn

Tab Bài học > Bài nghe của bạn. Ba cách: file .zip (khuyên dùng), chọn thư mục trên máy (cần quyền "Truy cập mọi tệp"), hoặc chọn nhiều file.

```
Khoa hoc/
  01 Bai mot/
    01 Main story.mp3
    01 Main story.txt      (hoặc .srt / .vtt)
    02 Mini story.mp3
    02 Mini story.srt
  02 Bai hai/
    ...
```

- Mỗi file nghe (mp3, m4a, wav, aac, ogg, flac) là một bài; mỗi thư mục con là một phần; xếp theo số trong tên.
- Lời: file .txt/.srt/.vtt cùng tên (không phân biệt hoa thường, dấu cách, gạch dưới), để cạnh file nghe hoặc ở thư mục khác trong khóa. Thư mục chỉ có 1 file nghe và 1 file lời thì tự ghép.
- Có lời thì mở được Đọc theo (chấm phát âm, tốc độ) và Nghe chép. Lời .srt/.vtt cho phép nghe chép bằng giọng gốc từng câu.
