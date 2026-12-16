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
- Cả 440 bài nghe đều có lời chạy theo audio: câu đang nghe được tô đậm, bấm một câu để nghe từ đó, bật lặp để nghe đi nghe lại một câu.
- Lời có PDF thì lấy từ PDF và khớp mốc thời gian bằng máy nghe chép (99,7% câu khớp). Phần không có PDF (đa số bài từ vựng, nhiều mini-story, bình luận, khoảng 42 giờ) thì lời do máy nghe chép (Whisper small.en), có thể sai vài từ, app có ghi chú điều này.
- Đọc theo, nghe chép, mini-story và kiểm tra nghe dùng chính giọng AJ trong bài (cắt từng câu từ file gốc). Câu nào không có trong file nghe thì đọc bằng giọng máy của điện thoại.

Tài liệu Effortless English có bản quyền. Repo này để riêng tư, chỉ dùng cá nhân.

Tạo lại dữ liệu bài từ bản sao của repo tài liệu:

```
python3 tool/mp3_durations.py filelist.txt tool/ajhoge_durations.json
python3 tool/build_ajhoge.py <thư mục repo tài liệu> filelist.txt tool/ajhoge_durations.json assets/ajhoge.json
```

`filelist.txt` là kết quả của `git ls-tree -r -l HEAD` trong repo tài liệu.

Lời và mốc thời gian do máy nghe chép: chạy workflow **Transcribe AJ Hoge audio** (faster-whisper trên GitHub Actions, theo `tool/asr_manifest.json`), gom kết quả về nhánh `asr-data` (ghi số lần chạy vào `runs.txt` trên nhánh đó), rồi thêm thư mục kết quả làm đối số thứ 5 cho `tool/build_ajhoge.py`.

## Bản 1.10: ba người đọc, chọn trong Cài đặt

- **Ba giọng sôi nổi:** giọng kể chuyện bản 1.9 đọc đều, thiếu cảm xúc. Giờ toàn bộ câu và đoạn văn của app (49 đoạn, 554 câu) được thu bằng 3 giọng đọc hăng hái hơn, đều là mô hình mã nguồn mở chạy miễn phí:
  - **Ryan** (mặc định): Qwen3-TTS, giọng có sẵn Ryan, được dặn đọc như một huấn luyện viên tiếng Anh đầy năng lượng.
  - **Dan:** Orpheus 3B (chạy bằng llama.cpp), giọng Mỹ tự nhiên như đang trò chuyện.
  - **Giọng Anh:** Qwen3-TTS, giọng Anh mô tả bằng lời rồi dùng đúng giọng đó cho mọi câu.
- **Chọn người đọc:** Cài đặt > Giọng đọc và nhận giọng > "Người đọc". Chạm vào một giọng để nghe thử ngay. Từ đơn vẫn dùng chung giọng Kokoro.
- Whisper nghe lại từng câu, câu nghe sai được thu lại tối đa 3 lần.
- Cách thu lại: workflow **Voice narrator** với `narrator` là `ryan`, `dan` hoặc `brit`; mỗi giọng nằm ở `assets/voice/TÊN/`. Mẫu thử ở nhánh `voice-samples-5`.

## Bản 1.9: IPA từng từ, mẹo nối âm, giọng đọc liền đoạn

- **IPA dưới từng từ:** mọi câu tiếng Anh do app tự có (bài đọc, góc nhìn, câu ví dụ, truyện hỏi đáp, luyện nói, ôn từ, bài AJ Hoge) hiện phiên âm Mỹ kiểu Cambridge dưới từng từ, có dấu nhấn âm. Từ điển phiên âm có 9.912 từ (CMUdict qua misaki, từ lạ thì dùng espeak).
- **Nối âm có tô sáng:** chỗ hai từ đọc dính vào nhau được gạch chân màu cam và có dấu ‿ trong IPA. Chạm nút "‿ N" cạnh câu để mở bảng "Phát âm câu": IPA khi đọc liền cả câu, từng mẹo nối âm bằng tiếng Việt (phụ âm nối nguyên âm, R nối, T đọc nhẹ thành "đ", hòa âm /j/ /w/, hai âm giống nhau, nuốt t/d, t+y thành "ch", bỏ âm h) và các từ đọc nhẹ (the, to, and, a, of...). Có nút nghe thường và nghe chậm.
- **Bật tắt:** nút IPA trên thanh tiêu đề: "Hiện IPA dưới từng từ" và "Tô sáng chỗ nối âm".
- **Giọng kể chuyện mới:** bản 1.8 thu và phát từng câu riêng, đọc nhanh nên nghe rời rạc. Giờ toàn bộ câu và đoạn văn của app (49 đoạn, 554 câu) được thu lại bằng một giọng nam Anh ấm, kể chuyện tự nhiên (Qwen3-TTS, mã nguồn mở Apache 2.0: tạo giọng từ mô tả một lần, rồi dùng đúng giọng đó cho mọi câu), nhanh hơn bản mẫu 1,05 lần. Mỗi đoạn văn được đọc liền trong một lần, màn Nghe phát liền cả đoạn; chữ vẫn sáng theo từ và câu. Chọn "lặp mỗi câu" nhiều lần thì vẫn phát từng câu. Whisper nghe lại đúng tất cả. Từ đơn vẫn dùng giọng Kokoro.
- Cách thu lại: workflow **Voice qwen** (giọng mẫu lấy từ lần chạy **Voice lab 3**), các giọng thử ở nhánh `voice-samples-2`, `voice-samples-3`, `voice-samples-4`.

## Bản 1.8: giọng đọc tự nhiên

- **Giọng thu sẵn có ngữ điệu:** câu và đoạn văn của 6 bài có sẵn, truyện hỏi đáp, câu ví dụ, câu trò chơi và lời nhắc trong app giờ được đọc bằng giọng thu sẵn có nhấn nhá (Chatterbox, mô hình mã nguồn mở), không còn giọng máy của điện thoại. Từ đơn trong sổ từ, từ điển chạm và trò chơi dùng giọng Kokoro rõ chữ. Chữ vẫn sáng theo từng từ khi nghe.
- **Máy nghe lại từng câu:** mỗi câu sau khi thu được Whisper nghe lại; câu nghe sai được thu lại tối đa 3 lần, câu nào vẫn sai thì để điện thoại đọc thay.
- **Bật tắt:** Cài đặt > Giọng đọc > "Giọng đọc tự nhiên". Giọng điện thoại vẫn dùng cho câu chưa thu sẵn và để nghe bạn nói. Bài của AJ Hoge vẫn là giọng thật của thầy.
- Cách thu lại: chạy `flutter test tool/voice/dump_texts_test.dart` để cập nhật `tool/voice/texts.json`, rồi chạy workflow **Voice gen** trên GitHub Actions; kết quả nằm ở `assets/voice/`.

## Bản 1.7: sao lưu, âm hay nhầm, báo cáo tuần, màn chào

- **Sao lưu và khôi phục:** Cài đặt > Dữ liệu > "Sao lưu ra file" lưu toàn bộ tiến độ (XP, chuỗi ngày, sổ từ, kỷ lục, cài đặt) vào một file `deepspeak-sao-luu-NGÀY.json` ở nơi bạn chọn. "Khôi phục từ file" cho xem file gồm bao nhiêu ngày học, XP, thẻ rồi mới thay. Nên sao lưu trước khi gỡ app để cài bản mới. Trợ lý nhắc sao lưu nếu đã hơn 7 ngày chưa lưu.
- **Âm hay nhầm:** mỗi câu trả lời ở trò Cặp âm dễ nhầm được ghi theo âm (l và r, i ngắn và i dài, th và s...). Âm nào đúng dưới 80% sau ít nhất 3 lần hiện ở khu trò chơi, kèm nút "Luyện riêng các âm này" chỉ ra các cặp từ của những âm đó. Trợ lý cũng gợi ý âm yếu nhất.
- **Báo cáo tuần:** nút biểu đồ ở trang Tiến bộ. Thẻ thành tích có phút học, XP, số ngày học, chuỗi ngày, biểu đồ 7 ngày, kỹ năng mạnh nhất, ngày chăm nhất; lưu được thành ảnh PNG để chia sẻ. Bên dưới là so sánh với tuần trước và gợi ý cho tuần tới. Chủ nhật và thứ Hai trợ lý nhắc xem báo cáo.
- **Màn chào lần đầu:** giới thiệu cách học, chọn mục tiêu mỗi ngày (10 đến 60 phút), chọn giọng đọc, bật nhắc học lúc 20:00. Có nút khôi phục bản sao lưu ngay từ đầu. Người đã dùng bản cũ không thấy màn này.

## Bản 1.6: khu trò chơi

Mở từ thẻ "Khu trò chơi" ở trang Hôm nay. Mọi trò dùng câu và từ trong bài của bạn.

- **Xếp câu:** nghe một câu kèm nghĩa tiếng Việt, chạm các từ theo đúng thứ tự. Chạm sai 2 lần là mất lượt đó.
- **Nghe chọn đúng:** nghe câu rồi chọn đúng câu giữa 3 câu chỉ khác nhau một âm hoặc một từ (he/she, in/on, think/sink, có hay không có -s, -ed). Không dùng các cặp đồng âm như there/their.
- **Cặp âm dễ nhầm:** 66 cặp từ người Việt hay nhầm (ship/sheep, light/right, think/sink, bike/bite, có hay không âm cuối). Chọn đúng xong có thể nói lại từ đó, máy nghe đúng thì được thêm 5 điểm.
- **Ghép từ nhanh:** 60 giây ghép từ tiếng Anh với nghĩa, lấy từ sổ từ của bạn trước rồi đến cụm từ trong bài. Sai bị trừ 3 giây, xong một bảng được cộng 5 giây.

Mỗi lượt 10 câu và 3 mạng. Trả lời đúng liền nhau được thêm điểm (combo). Điểm đổi ra XP (2 đến 40 XP một lượt), phá kỷ lục được thêm 10 XP. Có nhiệm vụ ngày "Chơi N lượt trò chơi" và 3 huy hiệu mới: Ham chơi ham học, Game thủ, Kỷ lục gia.

## Bản 1.3: song ngữ, tra từ, nghe nền

- **Song ngữ Anh Việt:** mỗi câu trong lời bài có nghĩa tiếng Việt, xem theo 3 chế độ: chỉ tiếng Anh, nhấn giữ câu để xem nghĩa, song ngữ. Khi bật "ẩn lời ở lượt nghe đầu", nghĩa chỉ hiện sau lượt nghe đầu tiên. Bản dịch do máy dịch (VietAI EnViT5) trên GitHub Actions, gói sẵn trong `assets/vi.json` nên dùng được không cần mạng; có thể chưa sát nghĩa ở vài câu.
- **Chạm từ để tra:** từ điển Anh Việt của Hồ Ngọc Đức (GPL), lọc còn các từ xuất hiện trong bài, gói trong `assets/dict.json`. Có phiên âm, nghĩa, ví dụ, nút đọc và nút thêm từ vào ôn tập.
- **Nghe nền:** tắt màn hình vẫn nghe, có nút phát, dừng, tua 10 giây trên màn hình khóa.
- **Tải cả khóa** một lần để nghe không cần mạng.
- **Kế hoạch 7 ngày** cho mỗi bài theo cách học sâu của AJ, và **nhắc học mỗi ngày** vào giờ bạn chọn.
- **Giao diện:** chọn Sáng, Tối hoặc Theo máy; font Be Vietnam Pro (SIL OFL, xem `assets/fonts/BeVietnamPro-OFL.txt`).

Tạo lại dữ liệu:

```
# dịch: chạy workflow "Translate lessons to Vietnamese" (models=envit5), kết quả ở nhánh mt-data
python3 -I tool/build_meanings.py <thư mục out-*.json> assets/vi.json
python3 -I tool/build_dictionary.py EVDatabase.db tool/mt_sentences.json assets/dict.json
```

## Bản 1.5: nhiệm vụ, hộp quà, gợi ý thông minh, hiệu ứng

- **Nhiệm vụ hằng ngày:** 3 nhiệm vụ mỗi ngày (thời gian, luyện tập, trí nhớ), khó dần theo cấp. Xong cả 3 thì mở hộp quà: 20 đến 50 XP, có khi kèm khiên giữ chuỗi.
- **Khiên giữ chuỗi:** cứ 7 ngày học liên tiếp được 1 khiên (giữ tối đa 2). Lỡ nghỉ một ngày thì khiên tự che, chuỗi ngày vẫn còn.
- **Combo:** ôn đúng liền nhiều thẻ thì combo tăng, cứ 5 thẻ đúng liền được thưởng thêm XP.
- **Gợi ý cho bạn:** máy chọn việc nên làm tiếp (cứu từ sắp quên, bước tiếp của bài, thẻ đến hạn, kỹ năng yếu nhất) và cho biết giờ bạn hay học, so sánh với tuần trước, dự báo ngày lên cấp.
- **Từ của ngày:** một từ trong sổ cần ôn nhất, chạm để lật nghĩa và nghe đọc.
- **Hiệu ứng:** pháo giấy khi lên cấp, có huy hiệu mới, mở hộp quà; XP bay lên khi nhận thưởng; số chạy, thẻ trượt, rung nhẹ khi trả lời; chuyển trang mượt hơn.

## Bản 1.4: điểm, thống kê, sổ từ, tự kiểm tra

- **XP và cấp độ:** mỗi phút luyện 2 XP, nghe trọn bài 10 XP, mỗi bài kiểm tra 5 đến 15 XP tùy điểm, mỗi lượt ôn 1 đến 4 XP, thêm một từ 2 XP. Cấp n cần 50·n·(n−1) XP. Dữ liệu cũ được quy đổi ra XP khi mở bản mới (`lib/logic/xp.dart`).
- **Huy hiệu và bản đồ kỹ năng:** 14 huy hiệu, sáu kỹ năng 0 đến 100 tính từ các bài kiểm tra gần nhất (`lib/logic/insights.dart`).
- **Thống kê giờ học:** giờ học ghi theo kỹ năng (nghe, nói, phát âm, nghe chép, từ vựng) và theo giờ trong ngày; xem theo 7 ngày, 30 ngày, 12 tháng, lịch 18 tuần.
- **Sổ từ:** mọi từ, cụm từ, câu đã lưu, kèm mức nhớ lúc này (90% vào ngày đến hạn ôn, giảm dần sau đó), giai đoạn Mới, Đang học, Đã nhớ, Thuộc lòng, và mục hay quên. Có từ đã tra.
- **Tự kiểm tra:** lật thẻ Anh → Việt, Việt → Anh hoặc trộn, tự chấm nhớ hay chưa (vuốt hoặc bấm). Mục chưa nhớ quay lại ôn sau 10 phút.
- **Lưu cả câu:** khi tra một từ trong bài, lưu luôn câu chứa nó cùng nghĩa tiếng Việt; từ được lưu kèm câu đó làm ví dụ.

## Kiểm thử

- `flutter test`: kiểm thử tự động (catalog thật, các màn hình, lời chạy theo audio, giọng gốc).
- Workflow **Device test (Android emulator)** chạy `integration_test/aj_flow_test.dart` trên máy Android ảo: tải bài thật, phát audio thật, bấm câu để nhảy, nghe hết bài, đọc theo, mini-story, nghe chép, kiểm tra nghe, nghe trực tuyến các phần khác, xóa bài đã tải. Micro được giả lập vì máy ảo không có người nói. Ảnh chụp màn hình và nhật ký nằm trên nhánh `device-shots`.
