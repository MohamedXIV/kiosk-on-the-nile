VAR character_id = "salma"
VAR topic_id = ""
VAR invitation = false
{invitation: -> invite}
-> selected

=== invite ===
{character_id:
- "salma": القعدة هادية قوي النهاردة.. لو فاضي شوية، نقعد نتكلم؟ # speaker:salma # duration:6 # loc:story.romance.invite_salma
- "mona": الهوا عند السور لطيف.. تحب تقف معايا دقيقتين؟ # speaker:mona # duration:6 # loc:story.romance.invite_mona
- "dina": قفلت النوتة خلاص.. عندك وقت لكلمتين بعيد عن الشغل؟ # speaker:dina # duration:6 # loc:story.romance.invite_dina
- else: سبت الكراسة شوية.. لو مش مشغول، نحكي شوية؟ # speaker:nour # duration:6 # loc:story.romance.invite_nour
}
* [طبعًا، أنا سامعك. # policy_choice:listen # loc:story.romance.invite_listen] -> selected
* [معلش، محتاج أقعد لوحدي شوية. # policy_choice:refuse # loc:story.romance.invite_refuse]
 ولا يهمك خالص، براحتك. # speaker:{character_id} # duration:5 # loc:story.romance.invite_refuse_reply
 -> END
* [نخليها بعدين على رواقة؟ # policy_choice:postpone # loc:story.romance.invite_postpone]
 أكيد، إحنا هنا كل يوم. # speaker:{character_id} # duration:5 # loc:story.romance.invite_postpone_reply
 -> END

=== selected ===
{topic_id:
- "romance_spark_salma": -> spark_salma
- "romance_quiet_salma": -> quiet_salma
- "romance_commit_salma": -> commit_salma
- "romance_spark_mona": -> spark_mona
- "romance_quiet_mona": -> quiet_mona
- "romance_commit_mona": -> commit_mona
- "romance_spark_dina": -> spark_dina
- "romance_quiet_dina": -> quiet_dina
- "romance_commit_dina": -> commit_dina
- "romance_spark_nour": -> spark_nour
- "romance_quiet_nour": -> quiet_nour
- "romance_commit_nour": -> commit_nour
- else: -> END
}

=== spark_salma ===
بقيت آخد بالي إني لما أخرج من المدرسة تعبانة، رجلي بتجيبني هنا قبل ما أفكر أروّح. مش بس عشان الشاي.. وجودك بيهدي الدنيا. # speaker:salma # duration:8 # loc:story.romance.salma_spark_1
* [وأنا كمان بستنى القعدة دي لما تيجي. # policy_choice:accept # loc:story.romance.salma_spark_accept]
 ابتسمت سلمى بهدوء.. حلو إن الكلام ده يطلع من غير تكلّف. خلينا على مهلنا. # speaker:salma # duration:7 # policy_action:spark # effect:semantic\|spark # loc:story.romance.salma_spark_accept_reply
 -> END
* [ده يسعدني والله، المكان دايمًا بيتك وأصحابك هنا. # policy_choice:friend # loc:story.romance.salma_spark_friend]
 تسلم يا معلم، الصداقة الهادية دي رزق لوحدها. # speaker:salma # duration:6 # policy_action:friend # effect:semantic\|friend # loc:story.romance.salma_spark_friend_reply
 -> END
* [نكمل كلامنا بعدين على مهلك. # policy_choice:postpone # loc:story.romance.salma_spark_postpone]
 براحتنا خالص. # speaker:salma # duration:4 # loc:story.romance.salma_spark_postpone_reply
 -> END

=== quiet_salma ===
النهاردة سيبت الكراسات في المدرسة وجيت أقعد معاك شوية من غير ما أستعجل. بقيت بحس إن فيه حد هنا بيفهمني من غير ما أشرح كتير. # speaker:salma # duration:8 # loc:story.romance.salma_quiet_1
* [وأنا مرتاحلك أكتر من أي حد بيعدّي هنا يا سلمى. # policy_choice:accept # loc:story.romance.salma_quiet_accept]
 أنا كمان.. بقيت أعدّي عشان أشوفك قبل أي حاجة تانية. # speaker:salma # duration:7 # policy_action:deepen # effect:semantic\|deepen # loc:story.romance.salma_quiet_accept_reply
 -> END
* [وجودك غالي عندي، ودايمًا أعتز بصحبتنا. # policy_choice:friend # loc:story.romance.salma_quiet_friend]
 وأنا كمان بعتز بيك جدًا، ومفيش حاجة هتغيّر راحتنا هنا. # speaker:salma # duration:7 # policy_action:friend # effect:semantic\|friend # loc:story.romance.salma_quiet_friend_reply
 -> END
* [خلينا نقعد في هدوء شوية. # policy_choice:postpone # loc:story.romance.salma_quiet_postpone]
 السكوت هنا مريح فعلًا. # speaker:salma # duration:5 # loc:story.romance.salma_quiet_postpone_reply
 -> END

=== commit_salma ===
بقالي فترة بفكر في حاجة، وحابة أقولها بصراحة وهدوء. أنا مش بتاعة كلام كتير، بس لو إنت حاسس نفس اللي أنا حاساه.. تحب نكمّل الطريق سوا على نور؟ # speaker:salma # duration:9 # loc:story.romance.salma_commit_1
* [أيوة يا سلمى.. أنا كمان عايز نكمّل سوا بجد. # policy_choice:commit # loc:story.romance.salma_commit_yes]
 الحمد لله إني اتكلمت. مفيش استعجال ولا دوشة.. كفاية إننا واضحين مع بعض. # speaker:salma # duration:8 # policy_action:commit # effect:semantic\|commit # loc:story.romance.salma_commit_yes_reply
 -> END
* [إنتي غالية عندي جدًا، بس الأصدق نفضل أصحاب قريبين. # policy_choice:friend # loc:story.romance.salma_commit_friend]
 أشكرك على صراحتك واحترامك. إحنا أصحاب بجد، ومكاني هنا هيفضل زي ما هو. # speaker:salma # duration:8 # policy_action:friend # effect:semantic\|friend # loc:story.romance.salma_commit_friend_reply
 -> END
* [اديني شوية أفكر وأرد عليكي بصدق. # policy_choice:postpone # loc:story.romance.salma_commit_postpone]
 خد كل وقتك، أنا ما بحبش الكلام المتسرّع. # speaker:salma # duration:6 # loc:story.romance.salma_commit_postpone_reply
 -> END

=== spark_mona ===
تصدق إني كنت باجي السور عشان أهرب من الدوشة، بس دلوقتي بقيت أبتسم أول ما أشوف نور الكشك من بعيد؟ # speaker:mona # duration:8 # loc:story.romance.mona_spark_1
* [النور بيحلى لما تعدّي يا منى. # policy_choice:accept # loc:story.romance.mona_spark_accept]
 يا سلام.. كلمة بسيطة بس فرقت معايا. خلينا نحكي تاني على مهلنا. # speaker:mona # duration:7 # policy_action:spark # effect:semantic\|spark # loc:story.romance.mona_spark_accept_reply
 -> END
* [الكورنيش بيزيد ونس بالجيران الطيبين زيك. # policy_choice:friend # loc:story.romance.mona_spark_friend]
 تسلم والله، الجيرة الحلوة نعمة. # speaker:mona # duration:6 # policy_action:friend # effect:semantic\|friend # loc:story.romance.mona_spark_friend_reply
 -> END
* [نكمّل كلامنا مرة تانية بهدوء. # policy_choice:postpone # loc:story.romance.mona_spark_postpone]
 على راحتك، السور مش هيروح في حتة. # speaker:mona # duration:5 # loc:story.romance.mona_spark_postpone_reply
 -> END

=== quiet_mona ===
كنت بلف اللفة الطويلة عشان الهوا، بس الصراحة بقيت أستنى أشوفك هنا كل ما أنزل. الكلام معاك ما بيتعبنيش أبدًا. # speaker:mona # duration:8 # loc:story.romance.mona_quiet_1
* [وأنا كمان بقيت أستنى طلتك عند السور يا منى. # policy_choice:accept # loc:story.romance.mona_quiet_accept]
 حلو إن الإحساس متبادل.. من غير ضغط ولا كلام كبير. # speaker:mona # duration:7 # policy_action:deepen # effect:semantic\|deepen # loc:story.romance.mona_quiet_accept_reply
 -> END
* [إنتي أجدع جارة وصاحبة هنا، دايمًا منوّرة. # policy_choice:friend # loc:story.romance.mona_quiet_friend]
 تسلم، والصحبة الهادية دي عندي بالدنيا. # speaker:mona # duration:6 # policy_action:friend # effect:semantic\|friend # loc:story.romance.mona_quiet_friend_reply
 -> END
* [خلينا نسمع صوت الميه شوية. # policy_choice:postpone # loc:story.romance.mona_quiet_postpone]
 أحلى حاجة هنا إن الصمت له معنى. # speaker:mona # duration:5 # loc:story.romance.mona_quiet_postpone_reply
 -> END

=== commit_mona ===
إحنا بقينا نعرف بعض كويس، والود اللي بيننا واضح حتى وإحنا ساكتين. لو عندك نفس النية.. تحب نكون لبعض ونكمّل سوا؟ # speaker:mona # duration:9 # loc:story.romance.mona_commit_1
* [أيوة يا منى، أنا كمان حابب نكمّل سوا بوضوح. # policy_choice:commit # loc:story.romance.mona_commit_yes]
 كده قلبي ارتاح.. نكمّل على مهلنا، زي ما بدأنا. # speaker:mona # duration:7 # policy_action:commit # effect:semantic\|commit # loc:story.romance.mona_commit_yes_reply
 -> END
* [بقدّرك جدًا، بس حابب نفضل أصحاب قريبين من غير ما أظلمك. # policy_choice:friend # loc:story.romance.mona_commit_friend]
 الصراحة أرحم وأكرم حاجة. هتفضل صاحب عزيز، وهعدّي أسلم عليك زي ما أنا. # speaker:mona # duration:8 # policy_action:friend # effect:semantic\|friend # loc:story.romance.mona_commit_friend_reply
 -> END
* [خليني أرتب كلامي وأرد عليكي بعدين. # policy_choice:postpone # loc:story.romance.mona_commit_postpone]
 براحتك خالص، أنا بحترم الهدوء في القرارات دي. # speaker:mona # duration:6 # loc:story.romance.mona_commit_postpone_reply
 -> END

=== spark_dina ===
أقولك سر صغير؟ في البداية جيت هنا عشان أكتب عن الكورنيش.. بس بقالي كام ليلة باجي عشان الكلام معاك، والنوتة بتفضل مقفولة. # speaker:dina # duration:8 # loc:story.romance.dina_spark_1
* [أحلى حاجة لما تسيبي النوتة ونقعد نتكلم بجد يا دينا. # policy_choice:accept # loc:story.romance.dina_spark_accept]
 ضحكت دينا بخفة.. طب كويس إنك واخد بالك. شكل القعدة هنا هتحلو أكتر. # speaker:dina # duration:7 # policy_action:spark # effect:semantic\|spark # loc:story.romance.dina_spark_accept_reply
 -> END
* [أهو الكلام الحلو والصحبة أجدع من أي مقال. # policy_choice:friend # loc:story.romance.dina_spark_friend]
 عندك حق، وأحلى حاجة إن الواحد يلاقي صاحب يسمعه من غير دوشة. # speaker:dina # duration:7 # policy_action:friend # effect:semantic\|friend # loc:story.romance.dina_spark_friend_reply
 -> END
* [نكمّل الحكاية دي مرة تانية. # policy_choice:postpone # loc:story.romance.dina_spark_postpone]
 ماشي، هسيبلك المسودة مفتوحة. # speaker:dina # duration:5 # loc:story.romance.dina_spark_postpone_reply
 -> END

=== quiet_dina ===
أنا طول اليوم بسأل الناس وأكتب عنهم، بس معاك إنت بالذات بحس إني مش محتاجة أدوّر على حكاية.. كفاية إننا قاعدين سوا. # speaker:dina # duration:8 # loc:story.romance.dina_quiet_1
* [وأنا بحب لما الليل ييجي وألاقيكي هنا يا دينا. # policy_choice:accept # loc:story.romance.dina_quiet_accept]
 بجد؟ كلامك ده أصدق من أي سطر كتبته الأسبوع ده. # speaker:dina # duration:7 # policy_action:deepen # effect:semantic\|deepen # loc:story.romance.dina_quiet_accept_reply
 -> END
* [إنتي صاحبة جدعة وحضورك بيفرح المكان دايمًا. # policy_choice:friend # loc:story.romance.dina_quiet_friend]
 تسلم، والجدعنة دي هي اللي بتخليني أرجع هنا كل ليلة. # speaker:dina # duration:7 # policy_action:friend # effect:semantic\|friend # loc:story.romance.dina_quiet_friend_reply
 -> END
* [نخلي الكلام ده لوقت أهدى. # policy_choice:postpone # loc:story.romance.dina_quiet_postpone]
 تمام، أنا مش مستعجلة. # speaker:dina # duration:5 # loc:story.romance.dina_quiet_postpone_reply
 -> END

=== commit_dina ===
خليني أتكلم من غير لف ودوران. أنا ارتحتلك جدًا، ومش عايزة نفضل نلمّح من بعيد.. لو إنت كمان شايفنا سوا، نبدأها بجد؟ # speaker:dina # duration:9 # loc:story.romance.dina_commit_1
* [أيوة يا دينا، أنا كمان عايز نكون سوا بجد. # policy_choice:commit # loc:story.romance.dina_commit_yes]
 كده الكلام يعجبني.. من غير تعقيد، ومع بعض على حلوة ومرة. # speaker:dina # duration:7 # policy_action:commit # effect:semantic\|commit # loc:story.romance.dina_commit_yes_reply
 -> END
* [إنتي عزيزة عليّا جدًا، بس الأصدق نفضل أصحاب. # policy_choice:friend # loc:story.romance.dina_commit_friend]
 بحترم صراحتك قوي. ولا يهمك، هنفضل أصحاب وهفضل آجي آكل الكبدة وأحكيلك أخبار الجريدة. # speaker:dina # duration:8 # policy_action:friend # effect:semantic\|friend # loc:story.romance.dina_commit_friend_reply
 -> END
* [محتاج أفكر شوية قبل ما أرد عليكي. # policy_choice:postpone # loc:story.romance.dina_commit_postpone]
 حقك طبعًا، خده براحتك. # speaker:dina # duration:5 # loc:story.romance.dina_commit_postpone_reply
 -> END

=== spark_nour ===
رسمت النيل من هنا عشر مرات، بس لاحظت في آخر صفحة إني رسمت ضوء الكشك قبل الفلوكة.. المكان بقى مرتبط بوجودك عندي. # speaker:nour # duration:8 # loc:story.romance.nour_spark_1
* [وأنا بقى يسعدني أشوفك بترسمي هنا كل عصر يا نور. # policy_choice:accept # loc:story.romance.nour_spark_accept]
 بجد؟ كده اللوحة الجاية هتطلع أدفى كمان. خلينا نقعد تاني قريب. # speaker:nour # duration:7 # policy_action:spark # effect:semantic\|spark # loc:story.romance.nour_spark_accept_reply
 -> END
* [الكشك منوّر بيكي وبكل رسوماتك الحلوة يا صديقتي. # policy_choice:friend # loc:story.romance.nour_spark_friend]
 تسلم، كلامك بيشجعني أكمل رسم والله. # speaker:nour # duration:6 # policy_action:friend # effect:semantic\|friend # loc:story.romance.nour_spark_friend_reply
 -> END
* [وريني الرسمة مرة تانية على رواقة. # policy_choice:postpone # loc:story.romance.nour_spark_postpone]
 أكيد، هجيبها معايا تاني. # speaker:nour # duration:5 # loc:story.romance.nour_spark_postpone_reply
 -> END

=== quiet_nour ===
عملتلك اسكتش صغير للكشك وقت المغرب.. مش حاجة رسمية، بس حسيت إني عايزة أسيبلك ذكرى من قعداتنا سوا. # speaker:nour # duration:8 # loc:story.romance.nour_quiet_1
* [دي أحلى حاجة حد ادهالي هنا يا نور.. إنتي قريبة من قلبي. # policy_choice:accept # loc:story.romance.nour_quiet_accept]
 فرحتيني والله.. أنا كمان بقيت أحس بدفء غريب كل ما أقعد معاك. # speaker:nour # duration:7 # policy_action:deepen # effect:semantic\|deepen # loc:story.romance.nour_quiet_accept_reply
 -> END
* [تسلم إيدك يا نور، هتفضل ذكرى جميلة لصداقتنا. # policy_choice:friend # loc:story.romance.nour_quiet_friend]
 شكرًا إنك بتقدّر الحاجات البسيطة دي.. صداقتنا غالية عندي. # speaker:nour # duration:7 # policy_action:friend # effect:semantic\|friend # loc:story.romance.nour_quiet_friend_reply
 -> END
* [هشوفها كويس بعدين على مهل. # policy_choice:postpone # loc:story.romance.nour_quiet_postpone]
 براحتك خالص، هي في الكراسة مش هتضيع. # speaker:nour # duration:5 # loc:story.romance.nour_quiet_postpone_reply
 -> END

=== commit_nour ===
أنا مش شاطرة في الكلام الكبير زي ما أنا في الرسم، بس حاسة إن وجودنا مع بعض بقى صادق وهادي. تحب نكمّل الطريق ده سوا؟ # speaker:nour # duration:9 # loc:story.romance.nour_commit_1
* [أيوة يا نور، يسعدني نكمّل سوا على مهلنا. # policy_choice:commit # loc:story.romance.nour_commit_yes]
 الحمد لله.. كده الدنيا بقت أدفى وأوضح. # speaker:nour # duration:7 # policy_action:commit # effect:semantic\|commit # loc:story.romance.nour_commit_yes_reply
 -> END
* [بقدّرك جدًا يا نور، بس الأفضل نفضل أصحاب قريبين. # policy_choice:friend # loc:story.romance.nour_commit_friend]
 شكرًا إنك صريح ولطيف. هفضل أرسم هنا وأوريك الكراسة زي ما إحنا، من غير أي زعل. # speaker:nour # duration:8 # policy_action:friend # effect:semantic\|friend # loc:story.romance.nour_commit_friend_reply
 -> END
* [خليني آخد نفسي وأرد عليكي بصدق. # policy_choice:postpone # loc:story.romance.nour_commit_postpone]
 أكيد، خده على مهلك خالص. # speaker:nour # duration:5 # loc:story.romance.nour_commit_postpone_reply
 -> END
