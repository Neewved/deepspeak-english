# DeepSpeak

Ứng dụng Flutter học tiếng Anh theo cách học sâu: nghe nhiều lần, trả lời mini-story bằng giọng nói, nhại giọng, nghe chép và ôn lặp ngắt quãng.
Bài học có sẵn là bài viết mới. Mục Effortless English · AJ Hoge (bên dưới) dùng tài liệu có bản quyền, chỉ để dùng cá nhân trong repo riêng tư này.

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

## Effortless English · AJ Hoge

Tab **Bài học** có mục **Effortless English · AJ Hoge** với 5 khóa, 126 bài: Original Effortless English, Real English, Flow English, Business English, Power English Now.

- Lời bài, bảng giải nghĩa cụm từ và câu hỏi mini-story lấy từ các file PDF, gói trong `assets/ajhoge.json`.
- File nghe (khoảng 6,2 GB) không nằm trong repo này. App tải từng bài khi bạn mở, lưu trên máy để nghe không cần mạng, hoặc nghe trực tuyến. Có nút xóa bài nghe đã tải trong màn thư viện.
- Mỗi bài có: nghe bài chính, từ vựng, mini-story, bình luận, góc nhìn (POV); trả lời mini-story bằng giọng nói; đọc theo và chấm phát âm, tốc độ nói; nghe chép; kiểm tra nghe (nghe câu, chọn từ đúng); thẻ cụm từ.
- Tốc độ nghe: app biết số từ và độ dài của mỗi bài nghe, nên sau mỗi lượt nghe hết bài, bạn chọn mình hiểu được bao nhiêu và app ghi lại tốc độ nghe (từ/phút) ở mức hiểu đó.
- Một số phần của bộ tài liệu không có lời (đa số bài từ vựng, mini-story khóa Original từ phần 2, phần bình luận), nên các phần đó chỉ nghe được, không chấm được.

Tài liệu Effortless English có bản quyền. Repo này để riêng tư, chỉ dùng cá nhân.

Tạo lại dữ liệu bài từ bản sao của repo tài liệu:

```
python3 tool/mp3_durations.py filelist.txt tool/ajhoge_durations.json
python3 tool/build_ajhoge.py <thư mục repo tài liệu> filelist.txt tool/ajhoge_durations.json assets/ajhoge.json
```

`filelist.txt` là kết quả của `git ls-tree -r -l HEAD` trong repo tài liệu.
