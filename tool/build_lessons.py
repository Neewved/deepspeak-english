"""Builds assets/lessons.json from the original lesson content below.

All stories, mini-stories and point-of-view texts are original writing for
this app. They follow the Effortless English ideas (learn with your ears,
deep repetition, mini-stories with many easy questions, point-of-view
retelling in other tenses) but copy none of its lessons.

Mini-story lines:
  S: statement (the learner just listens, maybe says "Ahh!")
  Q: question | model answer | keyword groups
     keyword groups are separated by ';', alternatives inside a group by ','.
     Every group must be heard for the answer to count.
"""
import json
import pathlib
import textwrap

LESSONS = []


def lesson(id, title, title_vi, level, summary_vi, text, vocab, mini, pov_title,
           pov_tense, pov, speak):
    items = []
    for raw in textwrap.dedent(mini).strip().splitlines():
        raw = raw.strip()
        if not raw:
            continue
        kind, body = raw.split(':', 1)
        body = body.strip()
        if kind == 'S':
            items.append({'type': 'statement', 'text': body})
        elif kind == 'Q':
            q, a, k = [p.strip() for p in body.split('|')]
            groups = [[w.strip().lower() for w in g.split(',') if w.strip()]
                      for g in k.split(';')]
            items.append({'type': 'question', 'text': q, 'answer': a,
                          'keywords': groups})
        else:
            raise ValueError(raw)
    LESSONS.append({
        'id': id,
        'title': title,
        'titleVi': title_vi,
        'level': level,
        'summaryVi': summary_vi,
        'paragraphs': [p.strip().replace('\n', ' ')
                       for p in textwrap.dedent(text).strip().split('\n\n')],
        'vocab': [{'phrase': p, 'meaning': m, 'example': e}
                  for p, m, e in vocab],
        'miniStory': items,
        'pov': {
            'title': pov_title,
            'tense': pov_tense,
            'paragraphs': [p.strip().replace('\n', ' ')
                           for p in textwrap.dedent(pov).strip().split('\n\n')],
        },
        'speakPrompts': speak,
    })


lesson(
    'ears', 'Learning With Your Ears', 'Học bằng đôi tai', 1,
    'Bài mở đầu: vì sao học bằng tai, nghe lặp lại nhiều lần và nói thoải mái '
    'giúp bạn nói được tiếng Anh.',
    """
    Most people learn English with their eyes. They read textbooks. They study
    grammar rules. They memorize long lists of words. After many years, they can
    pass a test, but they cannot speak. They feel nervous. They think too much
    before every sentence.

    Children learn a language in a different way. They learn with their ears. A
    baby listens to her mother every day for many months. She hears the same
    words again and again. She does not study grammar. She does not take tests.
    One day she starts to speak, and her speech is natural.

    You can learn like that too. Listen to easy English every day. Choose stories
    that you understand and enjoy. Listen to the same story many times, maybe
    every day for a week. Each time, you notice something new. Slowly the words
    and phrases move from your head into your body.

    Speak, but do not worry about mistakes. Answer questions quickly with short
    answers. Feel relaxed and energetic when you practice. Smile. Move your body.
    When you feel good, your brain learns faster.

    Learning English is not a school subject. It is a skill, like riding a bike.
    So stop studying. Start listening, start enjoying, and start speaking.
    """,
    [
        ('with your ears', 'bằng đôi tai', 'Children learn a language with their ears.'),
        ('again and again', 'lặp đi lặp lại', 'She hears the same words again and again.'),
        ('memorize', 'học thuộc lòng', 'They memorize long lists of words.'),
        ('feel nervous', 'cảm thấy lo lắng, hồi hộp', 'I feel nervous before every test.'),
        ('notice something new', 'nhận ra điều gì đó mới', 'Each time, you notice something new.'),
        ('worry about mistakes', 'lo lắng về lỗi sai', 'Do not worry about mistakes.'),
        ('relaxed and energetic', 'thư thái và tràn đầy năng lượng', 'Feel relaxed and energetic when you practice.'),
        ('a skill, like riding a bike', 'một kỹ năng, giống như đi xe đạp', 'English is a skill, like riding a bike.'),
    ],
    """
    S: There was a student named Ben.
    Q: Was there a student? | Yes, there was. There was a student named Ben. | yes,yeah,yep,sure,ben,student
    S: Ben wanted to speak English.
    Q: Did Ben want to speak Chinese? | No, he didn't. He wanted to speak English. | no,not,english
    Q: What did Ben want to speak? | English. He wanted to speak English. | english
    S: Ben studied grammar for ten years.
    Q: How long did Ben study grammar? | Ten years. He studied grammar for ten years. | ten,10
    Q: Did Ben study grammar for ten days? | No, not ten days. Ten years! | no,not,years,year
    S: After ten years, Ben still could not speak.
    Q: Could Ben speak after ten years? | No, he couldn't. He still could not speak. | no,not,couldn't,could not
    S: Ben was very sad. He was so sad that he cried for three hours.
    Q: Was Ben happy? | No, he wasn't happy. He was very sad. | no,not,sad
    Q: How long did Ben cry? | Three hours. He cried for three hours. | three,3
    S: Then Ben met a little girl named Anna. Anna was only five years old, but she spoke English perfectly.
    Q: Who did Ben meet? | A little girl named Anna. | anna,girl,ana
    Q: How old was Anna? | Five. She was five years old. | five,5
    Q: Did Anna speak English badly? | No! She spoke English perfectly. | no,not,perfect,perfectly,well
    S: Anna said, "Ben, stop reading. Use your ears!"
    Q: What did Anna tell Ben to use? | His ears. She told him to use his ears. | ear,ears
    S: So Ben listened to English stories every day. Six months later, he spoke English easily and happily.
    Q: What did Ben listen to? | English stories. | story,stories
    Q: How does Ben speak English now? | Easily and happily. | easily,easy,happily,happy,well,good,great
    """,
    'Ben kể lại', 'Quá khứ, ngôi thứ nhất',
    """
    Last year, I learned English with my eyes. I read textbooks. I studied grammar
    rules. I memorized long lists of words. I passed my tests, but I could not
    speak. I felt nervous. I thought too much before every sentence.

    Then I noticed how my little niece learned. She learned with her ears. She
    listened to her mother every day. She heard the same words again and again.
    One day she started to speak, and her speech was natural.

    So I changed. I listened to easy stories every day. I listened to the same
    story many times. I answered questions quickly, and I did not worry about
    mistakes. I felt relaxed and energetic. Now English is not a school subject
    for me. It is a skill, and I use it every day.
    """,
    ['How did you learn English at school?', 'What kind of stories do you enjoy?',
     'Why do you want to speak English?'],
)

lesson(
    'coffee', 'The Wrong Coffee', 'Ly cà phê nhầm', 1,
    'Lan gọi cà phê đen nhưng nhân viên mới mang nhầm trà sữa. Một lỗi nhỏ '
    'mang lại cho cô món mới và một người bạn mới.',
    """
    Every morning, Lan goes to a small coffee shop near her office. She always
    orders the same drink: a hot black coffee with no sugar. The coffee shop is
    warm and quiet, and it smells wonderful.

    One Monday morning, the shop is very busy. There is a new barista behind the
    counter. His name is David, and he looks nervous. Lan orders her black
    coffee, pays, and sits down by the window.

    A few minutes later, David brings her drink. Lan takes a sip, and her eyes
    open wide. It is not black coffee. It is a sweet iced milk tea with lots of
    sugar!

    David's face turns red. "I'm so sorry," he says. "It's my first day. I'll make
    you a new one right now."

    Lan laughs. "Don't worry," she says. "Actually, this is delicious. Maybe I
    need a change."

    Now, every morning, Lan orders a sweet iced milk tea. David remembers her
    order, and they always chat for a minute. A small mistake gave Lan a new
    favorite drink and a new friend.
    """,
    [
        ('orders the same drink', 'gọi cùng một món đồ uống', 'She always orders the same drink.'),
        ('smells wonderful', 'có mùi thơm tuyệt vời', 'The coffee shop smells wonderful.'),
        ('behind the counter', 'phía sau quầy', 'There is a new barista behind the counter.'),
        ('takes a sip', 'nhấp một ngụm', 'Lan takes a sip of her drink.'),
        ('her eyes open wide', 'mắt cô ấy mở to', 'She takes a sip, and her eyes open wide.'),
        ('his face turns red', 'mặt anh ấy đỏ lên', "David's face turns red."),
        ('right now', 'ngay bây giờ', "I'll make you a new one right now."),
        ('a new favorite drink', 'một món đồ uống yêu thích mới', 'A small mistake gave her a new favorite drink.'),
    ],
    """
    S: Lan loves coffee. She drinks ten cups of coffee every day.
    Q: Does Lan love tea? | No, she doesn't. She loves coffee. | no,not,coffee
    Q: How many cups of coffee does Lan drink every day? | Ten cups. | ten,10
    S: One day, Lan goes to a coffee shop on the moon.
    Q: Where is the coffee shop? | On the moon. | moon
    Q: Is the coffee shop in Hanoi? | No, it isn't. It's on the moon. | no,not,moon
    S: The barista is a big green robot. His name is David.
    Q: Who is the barista? | A big green robot named David. | robot,david
    Q: What color is the robot? | Green. | green
    Q: Is the robot small? | No, he isn't small. He's big. | no,not,big
    S: Lan orders a black coffee, but David gives her a bowl of noodles.
    Q: What does Lan order? | A black coffee. | coffee
    Q: Does David give her coffee? | No, he doesn't. He gives her a bowl of noodles. | no,not,noodle,noodles
    Q: What does David give her? | A bowl of noodles. | noodle,noodles
    S: Lan is surprised, but she eats the noodles. They are delicious!
    Q: Does Lan eat the noodles? | Yes, she does. | yes,yeah,eat,eats
    Q: Are the noodles terrible? | No, they aren't. They're delicious. | no,not,delicious,good
    S: Now Lan goes to the moon every day for noodles, not coffee.
    Q: Why does Lan go to the moon every day? | For noodles. | noodle,noodles
    """,
    'David kể lại', 'Quá khứ, ngôi thứ nhất',
    """
    Last Monday was my first day as a barista. The coffee shop was very busy, and
    I was nervous. A woman named Lan ordered a hot black coffee with no sugar. I
    made her drink and brought it to her table by the window.

    She took a sip, and her eyes opened wide. Oh no! I gave her a sweet iced milk
    tea with lots of sugar. My face turned red. I said, "I'm so sorry. It's my
    first day. I'll make you a new one right now."

    But Lan laughed. She said the tea was delicious and maybe she needed a
    change. Now she orders a sweet iced milk tea every morning. I always remember
    her order, and we chat for a minute. That small mistake gave me a new friend.
    """,
    ['What do you usually drink in the morning?',
     'Tell me about a small mistake that turned out well.',
     'Describe your favorite coffee shop.'],
)

lesson(
    'phone', 'The Phone in the Taxi', 'Chiếc điện thoại trên taxi', 1,
    'Nam bỏ quên điện thoại trên taxi trước cuộc họp quan trọng. Bác tài xế '
    'mang trả và chỉ xin anh tử tế với người khác.',
    """
    Nam is late for an important meeting. He runs out of his apartment and jumps
    into a taxi. During the ride, he answers emails on his phone. When the taxi
    stops, he pays quickly and runs into the building.

    At the meeting, Nam reaches into his pocket. His phone is not there. His
    heart starts to beat fast. All his photos, his contacts, and his work are on
    that phone. He left it in the taxi!

    After the meeting, Nam borrows a phone from a coworker and calls his own
    number. It rings and rings. Finally, a calm voice answers. "Hello, this is
    Hung, the taxi driver. I found your phone on the back seat."

    Hung drives all the way back across the city. He hands Nam the phone with a
    big smile. Nam tries to give him some money, but Hung shakes his head. "Just
    be kind to someone else today," he says.

    That evening, Nam helps an old woman carry her heavy bags up the stairs. He
    smiles. Kindness, he thinks, is like a phone call. It travels from person to
    person.
    """,
    [
        ('late for an important meeting', 'trễ một cuộc họp quan trọng', 'Nam is late for an important meeting.'),
        ('jumps into a taxi', 'nhảy lên một chiếc taxi', 'He runs out and jumps into a taxi.'),
        ('reaches into his pocket', 'thò tay vào túi', 'Nam reaches into his pocket.'),
        ('his heart starts to beat fast', 'tim anh ấy bắt đầu đập nhanh', 'His phone is gone, and his heart starts to beat fast.'),
        ('borrows a phone from a coworker', 'mượn điện thoại của đồng nghiệp', 'He borrows a phone from a coworker.'),
        ('it rings and rings', 'chuông đổ mãi', 'He calls his number. It rings and rings.'),
        ('shakes his head', 'lắc đầu', 'Hung smiles and shakes his head.'),
        ('be kind to someone else', 'tử tế với người khác', 'Just be kind to someone else today.'),
    ],
    """
    S: Nam has a very special phone. It is made of gold.
    Q: What is Nam's phone made of? | Gold. It's made of gold. | gold
    Q: Is Nam's phone made of plastic? | No, it isn't. It's made of gold. | no,not,gold
    S: One day, Nam leaves his gold phone in a taxi.
    Q: Where does Nam leave his phone? | In a taxi. | taxi,cab
    S: Nam is so worried that he runs around the city for six hours.
    Q: Is Nam relaxed? | No, he isn't. He's very worried. | no,not,worried
    Q: How long does Nam run around the city? | Six hours. | six,6
    S: Finally, a dog calls Nam. The dog is the taxi driver!
    Q: Who calls Nam? | A dog. The taxi driver is a dog. | dog
    Q: Is the taxi driver a man? | No, he isn't. The taxi driver is a dog. | no,not,dog
    S: The dog says, "I found your phone. I will give it back for one big bone."
    Q: What does the dog want? | One big bone. | bone
    Q: Does the dog want money? | No, he doesn't. He wants a bone. | no,not,bone
    S: Nam buys the biggest bone in the city and gives it to the dog.
    Q: Does Nam give the dog a bone? | Yes, he does. He gives him the biggest bone in the city. | yes,yeah,bone
    Q: Does Nam get his phone back? | Yes, he does. | yes,yeah,does
    S: Now the dog and Nam are best friends.
    Q: Who are best friends? | The dog and Nam. | dog
    """,
    'Ngày mai của Nam', 'Tương lai (will)',
    """
    Tomorrow, Nam will be late for an important meeting. He will run out of his
    apartment and jump into a taxi. During the ride, he will answer emails on
    his phone. When the taxi stops, he will pay quickly and run into the
    building.

    At the meeting, he will reach into his pocket, and his phone will not be
    there. His heart will start to beat fast. After the meeting, he will borrow a
    phone from a coworker and call his own number. A calm voice will answer. It
    will be Hung, the taxi driver.

    Hung will drive all the way back across the city and hand Nam the phone with
    a big smile. He will not take any money. He will just say, "Be kind to
    someone else today." And that evening, Nam will help an old woman carry her
    heavy bags up the stairs.
    """,
    ['Have you ever lost something important?',
     'Tell me about a kind stranger you met.',
     'What would you do if you found a phone in a taxi?'],
)

lesson(
    'rain', 'Running in the Rain', 'Chạy bộ dưới mưa', 2,
    'Thu luôn hẹn "mai sẽ tập". Một sáng mưa, bạn rủ đi chạy và cô học được '
    'rằng không cần thấy sẵn sàng, chỉ cần bắt đầu.',
    """
    For years, Thu said the same thing every morning: "I'll start exercising
    tomorrow." Tomorrow never came. She was always too tired, too busy, or too
    cold.

    One rainy Saturday, her friend Mai sent her a message. "Let's go running.
    Meet me at the lake in ten minutes." Thu looked out the window at the gray
    sky and the heavy rain. Every part of her wanted to stay in bed. But
    something inside her said, "Just go."

    She put on her old shoes and walked to the lake. Mai was already there,
    completely wet and laughing. They started to run slowly. After five minutes,
    Thu's legs hurt and she could not breathe well. She wanted to stop.

    "Don't think about the whole run," Mai said. "Just think about the next
    tree." So Thu ran to the next tree, and then the next one, and then the next
    one. The rain fell on her face, and suddenly she started to laugh too.

    That day, Thu ran three kilometers. It was not fast and it was not pretty,
    but it was a beginning. Now she runs every Saturday, rain or sun. She learned
    something simple: you don't need to feel ready. You just need to start.
    """,
    [
        ('tomorrow never came', 'ngày mai không bao giờ đến', 'She said "tomorrow", but tomorrow never came.'),
        ('every part of her wanted to stay in bed', 'cả người cô chỉ muốn nằm lì trên giường', 'Every part of her wanted to stay in bed.'),
        ('completely wet', 'ướt sũng', 'Mai was already there, completely wet.'),
        ('could not breathe well', 'khó thở', 'After five minutes, she could not breathe well.'),
        ('think about the next tree', 'chỉ nghĩ đến cái cây tiếp theo', "Don't think about the whole run. Just think about the next tree."),
        ('rain or sun', 'dù mưa hay nắng', 'Now she runs every Saturday, rain or sun.'),
        ('it was a beginning', 'đó là một sự khởi đầu', 'It was not fast, but it was a beginning.'),
        ("you don't need to feel ready", 'bạn không cần cảm thấy sẵn sàng', "You don't need to feel ready. You just need to start."),
    ],
    """
    S: Thu wants to run a marathon, but she hates running.
    Q: What does Thu want to run? | A marathon. | marathon
    Q: Does Thu love running? | No, she doesn't. She hates running. | no,not,hate,hates
    S: Every morning, Thu sleeps until noon.
    Q: When does Thu wake up? | At noon. She sleeps until noon. | noon,twelve,12
    S: One day, a giant duck knocks on her door. The duck says, "Let's go running!"
    Q: Who knocks on her door? | A giant duck. | duck
    Q: Is the duck small? | No, it isn't. It's a giant duck. | no,not,giant,big
    Q: What does the duck say? | "Let's go running!" | run,running
    S: Thu and the duck run in the rain for ten kilometers.
    Q: How far do they run? | Ten kilometers. | ten,10
    Q: Do they run in the sun? | No, they don't. They run in the rain. | no,not,rain
    S: The duck loves the rain because ducks love water.
    Q: Why does the duck love the rain? | Because ducks love water. | water
    S: Every day, the duck comes back, and Thu runs a little more.
    Q: Does the duck come back? | Yes, it does. It comes back every day. | yes,yeah,every
    S: One year later, Thu runs her marathon. The duck is waiting at the finish line.
    Q: Who is waiting at the finish line? | The duck. | duck
    Q: Does Thu finish the marathon? | Yes, she does. | yes,yeah,does
    """,
    'Thu kể lại', 'Hiện tại, ngôi thứ nhất',
    """
    For years, I say the same thing every morning: "I'll start exercising
    tomorrow." But tomorrow never comes. I am always too tired, too busy, or too
    cold.

    One rainy Saturday, my friend Mai sends me a message. She wants to go
    running at the lake. I look out the window at the heavy rain. Every part of
    me wants to stay in bed. But something inside me says, "Just go."

    I put on my old shoes and walk to the lake. Mai is already there, completely
    wet and laughing. After five minutes, my legs hurt and I cannot breathe well.
    Mai tells me to think about the next tree. So I run to the next tree, and
    then the next one. The rain falls on my face, and suddenly I start to laugh
    too. I run three kilometers. It is a beginning.
    """,
    ['What habit do you want to start?', 'Do you like rainy days? Why?',
     'Tell me about a time you started something without feeling ready.'],
)

lesson(
    'presentation', 'The Big Presentation', 'Buổi thuyết trình lớn', 2,
    'Kevin sợ nói tiếng Anh trước khách hàng. Quản lý khuyên anh bỏ tờ giấy và '
    'nói từ ý tưởng của mình. Giao tiếp tốt là thông điệp rõ và cảm xúc thật.',
    """
    Kevin works at a technology company in Da Nang. He is smart and hardworking,
    but he has one big fear: speaking English in front of people. Next Friday,
    he must give a presentation to a team of clients from Australia.

    For the first three days, Kevin writes every word of his speech on paper. He
    practices reading it again and again. But each time he reads it out loud,
    his voice shakes and he forgets his place.

    On Wednesday, his manager, Trang, finds him in an empty meeting room, staring
    at his notes. "Kevin," she says, "the clients don't want a perfect speech.
    They want to understand your idea. Put the paper down and just tell me about
    the project."

    So Kevin talks. He tells her why the project matters, what problem it solves,
    and how it helps real people. His sentences are simple. His grammar is not
    perfect. But his voice is strong, because he believes in the idea.

    On Friday, Kevin stands in front of the clients without any paper. He makes a
    few small mistakes, and nobody cares. At the end, the clients ask many
    questions and smile. Kevin realizes that good communication is not about
    perfect English. It is about a clear message and real feeling.
    """,
    [
        ('one big fear', 'một nỗi sợ lớn', 'He has one big fear: speaking in public.'),
        ('give a presentation', 'thuyết trình', 'He must give a presentation on Friday.'),
        ('out loud', 'thành tiếng', 'He reads his speech out loud.'),
        ('his voice shakes', 'giọng anh ấy run run', 'When he is nervous, his voice shakes.'),
        ('forgets his place', 'quên mất mình đang đọc tới đâu', 'He reads too fast and forgets his place.'),
        ('put the paper down', 'đặt tờ giấy xuống', 'Put the paper down and just talk.'),
        ('believes in the idea', 'tin vào ý tưởng', 'His voice is strong because he believes in the idea.'),
        ('a clear message', 'một thông điệp rõ ràng', 'Good communication is about a clear message.'),
    ],
    """
    S: Kevin has to give a presentation to one thousand penguins.
    Q: Who does Kevin give a presentation to? | To one thousand penguins. | penguin,penguins
    Q: How many penguins are there? | One thousand. | thousand,1000
    S: Kevin is so nervous that his knees are shaking like jelly.
    Q: Is Kevin calm? | No, he isn't. He's very nervous. | no,not,nervous
    Q: What are his knees shaking like? | Like jelly. | jelly
    S: He writes his speech on a piece of paper that is fifty meters long.
    Q: How long is the paper? | Fifty meters long. | fifty,50
    S: Suddenly, a strong wind blows the paper into the sea.
    Q: What happens to the paper? | The wind blows it into the sea. | sea,ocean,wind,water
    Q: Does Kevin still have his paper? | No, he doesn't. The wind blows it into the sea. | no,not
    S: Kevin has no choice. He speaks from his heart.
    Q: Does Kevin read from paper? | No, he doesn't. He speaks from his heart. | no,not,heart
    S: The penguins love his speech. They clap their wings for twenty minutes.
    Q: Do the penguins hate the speech? | No, they don't. They love it. | no,not,love
    Q: How long do the penguins clap? | For twenty minutes. | twenty,20
    S: Now Kevin gives presentations every week, but only to penguins.
    Q: Who does Kevin give presentations to now? | Only to penguins. | penguin,penguins
    """,
    'Trang kể lại', 'Quá khứ, góc nhìn người quản lý',
    """
    Last month, my team member Kevin had to give a presentation to clients from
    Australia. Kevin was smart and hardworking, but he was afraid of speaking
    English in front of people.

    For three days, he wrote every word of his speech on paper and read it again
    and again. On Wednesday, I found him in an empty meeting room, staring at his
    notes. His voice was shaking. I told him that the clients did not want a
    perfect speech. They wanted to understand his idea.

    So he put the paper down and talked to me about the project. His sentences
    were simple, and his grammar was not perfect, but his voice was strong. On
    Friday, he spoke without any paper. He made a few small mistakes, and nobody
    cared. The clients asked many questions and smiled. I was very proud of him.
    """,
    ['Tell me about your job or your studies.',
     'What makes you nervous when you speak English?',
     'Explain one project you believe in.'],
)

lesson(
    'soup', "Grandma's Recipe", 'Công thức của bà', 2,
    'Hoa nhớ nhà nên gọi bà để học nấu canh gà. Nồi thứ ba mới đúng vị tuổi thơ, '
    'và giờ chủ nhật nào cô cũng nấu mời bạn bè.',
    """
    When Hoa was a child, she spent every summer at her grandmother's house in
    the countryside. Every Sunday, her grandmother cooked a big pot of chicken
    soup with ginger and green onions. The whole house smelled warm and sweet.

    Hoa always asked, "Grandma, how do you make it?" And her grandmother always
    answered with a smile, "A little of this, a little of that, and a lot of
    love."

    Years later, Hoa moved to a big city for work. She was busy and often lonely.
    One cold evening, she felt homesick, so she called her grandmother.
    "Grandma, please teach me your soup," she said.

    This time, her grandmother explained every step. Hoa wrote everything down.
    She bought fresh chicken, ginger, onions, and rice at the market. She cooked
    slowly, tasting the soup again and again.

    The first pot was too salty. The second pot was too plain. But the third pot
    tasted exactly like her childhood. Hoa closed her eyes and smiled. Now she
    cooks the soup every Sunday and invites her friends from work. Her apartment
    smells warm and sweet, just like her grandmother's house.
    """,
    [
        ('in the countryside', 'ở vùng quê', "Her grandmother's house is in the countryside."),
        ('a big pot of chicken soup', 'một nồi canh gà lớn', 'She cooked a big pot of chicken soup.'),
        ('a little of this, a little of that', 'một chút cái này, một chút cái kia', 'A little of this, a little of that, and a lot of love.'),
        ('felt homesick', 'thấy nhớ nhà', 'One cold evening, she felt homesick.'),
        ('explained every step', 'giải thích từng bước', 'This time, her grandmother explained every step.'),
        ('too salty', 'mặn quá', 'The first pot was too salty.'),
        ('too plain', 'nhạt quá', 'The second pot was too plain.'),
        ('tasted exactly like her childhood', 'có vị y hệt tuổi thơ', 'The third pot tasted exactly like her childhood.'),
    ],
    """
    S: Hoa's grandmother makes the best soup in the world.
    Q: Who makes the best soup in the world? | Hoa's grandmother. | grandmother,grandma
    Q: Does she make the worst soup? | No, she doesn't. She makes the best soup in the world. | no,not,best
    S: Her soup is so delicious that people fly from Paris to eat it.
    Q: Where do people fly from? | From Paris. | paris
    Q: Why do they fly from Paris? | To eat her soup. | soup,eat
    S: The secret ingredient is a magic banana.
    Q: What is the secret ingredient? | A magic banana. | banana
    Q: Is the secret ingredient an apple? | No, it isn't. It's a magic banana. | no,not,banana
    S: One day, a cat steals the magic banana.
    Q: Who steals the banana? | A cat. | cat
    S: Without the banana, the soup tastes like old socks.
    Q: What does the soup taste like? | Like old socks. | sock,socks
    Q: Is the soup delicious now? | No, it isn't. It tastes like old socks. | no,not
    S: Hoa finds the cat and trades the banana for a fish.
    Q: What does Hoa give the cat? | A fish. | fish
    Q: Does Hoa get the banana back? | Yes, she does. | yes,yeah,does
    S: Now the soup is delicious again, and the cat comes every Sunday for fish.
    Q: When does the cat come? | Every Sunday. | sunday
    """,
    'Hoa ngày nhỏ', 'Hiện tại, ngôi thứ ba',
    """
    Hoa is a child, and she spends every summer at her grandmother's house in the
    countryside. Every Sunday, her grandmother cooks a big pot of chicken soup
    with ginger and green onions. The whole house smells warm and sweet.

    Hoa always asks how to make it, and her grandmother always says, "A little of
    this, a little of that, and a lot of love."

    Years later, Hoa lives in a big city. She is busy and often lonely. One cold
    evening, she feels homesick and calls her grandmother. This time, her
    grandmother explains every step, and Hoa writes everything down. The first
    pot is too salty. The second pot is too plain. But the third pot tastes
    exactly like her childhood. Now Hoa cooks the soup every Sunday for her
    friends.
    """,
    ['What food reminds you of your childhood?',
     'Who taught you to cook?', 'Describe a family tradition you love.'],
)

out = pathlib.Path(__file__).resolve().parent.parent / 'assets' / 'lessons.json'
out.parent.mkdir(exist_ok=True)
out.write_text(json.dumps({'version': 1, 'lessons': LESSONS}, ensure_ascii=False,
                          indent=1), encoding='utf-8')
print('wrote', out, len(LESSONS), 'lessons')
