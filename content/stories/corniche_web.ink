INCLUDE context.inkinc
VAR invitation = false
{invitation: -> invite}
-> dispatch

=== invite ===
{character_id:
- "dina": لو مش مشغول دقيقة، في حكاية عايزة أسألك فيها. # speaker:dina # duration:5 # loc:story.corniche_web.inv_dina
- "nour": الهوا جميل قوي.. فاضي نتكلم شوية؟ # speaker:nour # duration:5 # loc:story.corniche_web.inv_nour
- "salma": القعدة هادية.. عندك دقيقة ندردش؟ # speaker:salma # duration:5 # loc:story.corniche_web.inv_salma
- "mona": واقفة عند السور.. تحب نتكلم كلمتين؟ # speaker:mona # duration:5 # loc:story.corniche_web.inv_mona
- "hassan": النسمة طيبة النهاردة.. تقعد معايا شوية؟ # speaker:hassan # duration:5 # loc:story.corniche_web.inv_hassan
- "nadia": استنى دقيقة يا معلم، كنت عايزة أقولك حاجة. # speaker:nadia # duration:5 # loc:story.corniche_web.inv_nadia
- else: لو فاضي شوية، نقعد ناخد نفسنا. # speaker:amgad # duration:5 # loc:story.corniche_web.inv_amgad
}
* [أهلًا بيك، أنا سامع. # policy_choice:listen # loc:story.corniche_web.inv_listen] -> dispatch
* [معلش، محتاج أرتاح شوية لوحدي. # policy_choice:refuse # loc:story.corniche_web.inv_refuse]
 ولا يهمك، براحتك خالص. # speaker:{character_id} # duration:5 # loc:story.corniche_web.inv_refuse_reply
 -> END
* [نخليها بعدين على رواقة؟ # policy_choice:postpone # loc:story.corniche_web.inv_postpone]
 أكيد، نتكلم وقت تاني. # speaker:{character_id} # duration:5 # loc:story.corniche_web.inv_postpone_reply
 -> END

=== dispatch ===
{topic_id:
- "peer_dina_nour": -> peer_dina_nour
- "peer_salma_mona": -> peer_salma_mona
- "peer_hassan_dina": -> peer_hassan_dina
- "peer_nadia_salma": -> peer_nadia_salma
- "meet_dina": -> meet_dina
- "meet_nour": -> meet_nour
- "meet_salma": -> meet_salma
- "meet_mona": -> meet_mona
- "meet_amgad": -> meet_amgad
- "meet_hassan": -> meet_hassan
- "meet_nadia": -> meet_nadia
- "dina_article_open": -> dina_article_open
- "nour_sketches_open": -> nour_sketches_open
- "dina_nour_ask": -> dina_nour_ask
- "dina_nour_answer": -> dina_nour_answer
- "dina_nour_return": -> dina_nour_return
- "salma_evening_open": -> salma_evening_open
- "mona_salma_ask": -> mona_salma_ask
- "mona_salma_answer": -> mona_salma_answer
- "mona_salma_return": -> mona_salma_return
- "hassan_old_cairo_open": -> hassan_old_cairo_open
- "amgad_old_cairo_open": -> amgad_old_cairo_open
- "dina_hassan_ask": -> dina_hassan_ask
- "dina_hassan_answer": -> dina_hassan_answer
- "dina_hassan_return": -> dina_hassan_return
- "nadia_salma_ask": -> nadia_salma_ask
- "nadia_salma_answer": -> nadia_salma_answer
- "nadia_salma_return": -> nadia_salma_return
- else: -> END
}

=== peer_dina_nour ===
{line_variant:
- 0:
 الرسمة دي لسه طازة يا نور؟ تفاصيل الفلوكة فيها روح بجد. # speaker:dina # duration:5 # effect:world\|peer_relation\|dina\|nour\|familiarity\|1 # effect:world\|peer_relation\|nour\|dina\|familiarity\|1 # loc:story.corniche_web.peer_dn_0a
 شكرًا يا دينا.. كنت بحاول ألحق لون الميه قبل ما الدنيا تضلم. # speaker:nour # duration:5 # autonomous:dina_nour_ambient_end # loc:story.corniche_web.peer_dn_0b
- else:
 بكتب مقال عن كورنيش زمان، ورسوماتك دي بتحكي اللي الكلام ما بيوصلهوش. # speaker:dina # duration:6 # effect:world\|peer_relation\|dina\|nour\|familiarity\|1 # effect:world\|peer_relation\|nour\|dina\|familiarity\|1 # loc:story.corniche_web.peer_dn_1a
 لو حابة تشوفي باقي الكراسة، نقدر نقعد ونختار حاجة تناسب المقال. # speaker:nour # duration:6 # autonomous:dina_nour_ambient_end # loc:story.corniche_web.peer_dn_1b
}
* [رسومات نور مع كلامك هيعملوا حكاية حلوة قوي. # loc:story.corniche_web.peer_dn_c1]
 شوفت؟ ده اللي كنت بقوله بالظبط! # speaker:dina # duration:4.5 # loc:story.corniche_web.peer_dn_c1a
 تسلم يا معلم، شجعتوني بجد. # speaker:nour # duration:4.5 # loc:story.corniche_web.peer_dn_c1b
 -> END
* [(اسمعهم وابتسم من غير ما تقاطع) # loc:story.corniche_web.peer_dn_c2]
 -> dina_nour_ambient_end

=== dina_nour_ambient_end ===
 خلاص يا نور، هتلاقيني هنا بالليل ونراجع الصفحات سوا. # speaker:dina # duration:5 # loc:story.corniche_web.peer_dn_end1
 اتفقنا، هجيبلك الكراسة التانية معايا كمان. # speaker:nour # duration:5 # loc:story.corniche_web.peer_dn_end2
 -> END

=== peer_salma_mona ===
{line_variant:
- 0:
 يوم المدرسة كان طويل يا منى، بس أول ما قعدت هنا دماغي فكت. # speaker:salma # duration:5 # effect:world\|peer_relation\|salma\|mona\|familiarity\|1 # effect:world\|peer_relation\|mona\|salma\|familiarity\|1 # loc:story.corniche_web.peer_sm_0a
 ربنا يعينك يا سلمى.. القعدة عند النيل هي الدوا الوحيد للصداع. # speaker:mona # duration:5 # autonomous:salma_mona_ambient_end # loc:story.corniche_web.peer_sm_0b
- else:
 ما شفتكيش امبارح يا سلمى، قلقت عليكي شوية. # speaker:mona # duration:5 # effect:world\|peer_relation\|salma\|mona\|familiarity\|1 # effect:world\|peer_relation\|mona\|salma\|familiarity\|1 # loc:story.corniche_web.peer_sm_1a
 تسلمي على سؤالك.. كنت غرقانة في تصحيح الكراسات بس النهاردة هربت بدري. # speaker:salma # duration:6 # autonomous:salma_mona_ambient_end # loc:story.corniche_web.peer_sm_1b
}
* [منوّرين الكورنيش، الهوا النهاردة يستاهل القعدة. # loc:story.corniche_web.peer_sm_c1]
 بنورك يا معلم، كفاية هدوء المكان. # speaker:salma # duration:4.5 # loc:story.corniche_web.peer_sm_c1a
 فعلًا، القعدة هنا بترد الروح. # speaker:mona # duration:4.5 # loc:story.corniche_web.peer_sm_c1b
 -> END
* [(سيبهم يكملوا دردشتهم براحتهم) # loc:story.corniche_web.peer_sm_c2]
 -> salma_mona_ambient_end

=== salma_mona_ambient_end ===
 خدي بالك من نفسك يا سلمى، ونتقابل عند السور تاني. # speaker:mona # duration:5 # loc:story.corniche_web.peer_sm_end1
 وإنتي كمان يا منى، أشوفك على خير. # speaker:salma # duration:5 # loc:story.corniche_web.peer_sm_end2
 -> END

=== peer_hassan_dina ===
{line_variant:
- 0:
 بتقولي بتكتبي عن أكشاك النيل زمان يا بنتي؟ أيامها كان الكشك ليه راديو واحد والناس تتلم حوليه. # speaker:hassan # duration:6 # effect:world\|peer_relation\|hassan\|dina\|familiarity\|1 # effect:world\|peer_relation\|dina\|hassan\|familiarity\|1 # loc:story.corniche_web.peer_hd_0a
 الله يا أستاذ حسن! التفاصيل دي بالذات هي اللي بدور عليها للمقال. # speaker:dina # duration:5 # autonomous:hassan_dina_ambient_end # loc:story.corniche_web.peer_hd_0b
- else:
 عم أمجد كمان حكالي عن جوابات الجيران اللي كانت بتتساب في الكشك. # speaker:dina # duration:6 # effect:world\|peer_relation\|hassan\|dina\|familiarity\|1 # effect:world\|peer_relation\|dina\|hassan\|familiarity\|1 # loc:story.corniche_web.peer_hd_1a
 آه والله، كان صاحب الكشك حافظ أخبار الشارع كله من غير ما يفشي سر. # speaker:hassan # duration:6 # autonomous:hassan_dina_ambient_end # loc:story.corniche_web.peer_hd_1b
}
* [الحكايات القديمة دي هي روح الكورنيش بجد. # loc:story.corniche_web.peer_hd_c1]
 تسلم يا ابني، اللي يحافظ على الونس بيحافظ على البلد. # speaker:hassan # duration:5 # loc:story.corniche_web.peer_hd_c1a
 الجملة دي هكتبها في أول المقال يا أستاذ حسن! # speaker:dina # duration:5 # loc:story.corniche_web.peer_hd_c1b
 -> END
* [(اسمعهم بهدوء) # loc:story.corniche_web.peer_hd_c2]
 -> hassan_dina_ambient_end

=== hassan_dina_ambient_end ===
 لو افتكرت حكاية تانية هقولهالك المرة الجاية يا بنتي. # speaker:hassan # duration:5 # loc:story.corniche_web.peer_hd_end1
 متشكرة جدًا يا أستاذ حسن، هعدّي أسمعك تاني. # speaker:dina # duration:5 # loc:story.corniche_web.peer_hd_end2
 -> END

=== peer_nadia_salma ===
{line_variant:
- 0:
 إزيك يا سلمى يا حبيبتي؟ أوعي تقولي إنك نازلة على شاي بس من غير أكل! # speaker:nadia # duration:5 # effect:world\|peer_relation\|nadia\|salma\|familiarity\|1 # effect:world\|peer_relation\|salma\|nadia\|familiarity\|1 # loc:story.corniche_web.peer_ns_0a
 والله أكلت لقمة في المدرسة يا مدام نادية، بس الشاي هنا بيعدل مزاجي. # speaker:salma # duration:5 # autonomous:nadia_salma_ambient_end # loc:story.corniche_web.peer_ns_0b
- else:
 ربنا يقويكي على العيال والدروس يا سلمى، بس لازم تريّحي شوية. # speaker:nadia # duration:5 # effect:world\|peer_relation\|nadia\|salma\|familiarity\|1 # effect:world\|peer_relation\|salma\|nadia\|familiarity\|1 # loc:story.corniche_web.peer_ns_1a
 كلامك دايمًا بيطمني يا مدام نادية، ربنا يخليكي لينا. # speaker:salma # duration:5 # autonomous:nadia_salma_ambient_end # loc:story.corniche_web.peer_ns_1b
}
* [مدام نادية عندها حق، كوباية الشاي أحلى بعد لقمة. # loc:story.corniche_web.peer_ns_c1]
 شوفتي يا سلمى؟ حتى المعلم بيشهد معايا! # speaker:nadia # duration:4.5 # loc:story.corniche_web.peer_ns_c1a
 حاضر، مش هقدر عليكم إنتوا الاتنين. # speaker:salma # duration:4.5 # loc:story.corniche_web.peer_ns_c1b
 -> END
* [(سيبهم في هزارهم الحلو) # loc:story.corniche_web.peer_ns_c2]
 -> nadia_salma_ambient_end

=== nadia_salma_ambient_end ===
 يلا يا حبيبتي، خدي بالك من نفسك وأشوفك في الشارع. # speaker:nadia # duration:5 # loc:story.corniche_web.peer_ns_end1
 تسلمي يا مدام نادية، مع السلامة. # speaker:salma # duration:5 # loc:story.corniche_web.peer_ns_end2
 -> END

=== meet_dina ===
أنا دينا، بدرس إعلام وبحب أكتب عن الناس البسيطة وحكايات القاهرة. الكورنيش بالليل هو أحسن مكان أسمع فيه. # speaker:dina # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_dina
-> END

=== meet_nour ===
أنا نور، في كلية عمارة وبنزل أرسم النيل والفلوكة قبل المغرب. الكشك هنا زاويته حلوة قوي في الرسم. # speaker:nour # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_nour
-> END

=== meet_salma ===
سلمى، مدرسة في المدرسة اللي ورا الشارع. بحب أعدّي هنا بعد الحصص أشم هوا بعيد عن دوشة الفصول. # speaker:salma # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_salma
-> END

=== meet_mona ===
أنا منى، جارتكم من آخر الشارع. مش دايمًا بطلب حاجة، بس الوقفة هنا عند السور بترجعلي هدوئي. # speaker:mona # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_mona
-> END

=== meet_amgad ===
عمك أمجد، من المكتب اللي أول الشارع. كوباية شاي وكلمتين ع الكورنيش قبل البيت هم أحلى ختام لليوم. # speaker:amgad # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_amgad
-> END

=== meet_hassan ===
أستاذ حسن، طلعت معاش من سنين بس لسه متعود على المشية دي جنب الميه. السكوت هنا له قيمة. # speaker:hassan # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_hassan
-> END

=== meet_nadia ===
أنا مدام نادية، ساكنة في الشارع اللي ورا وبعدّي وأنا راجعة من عند أختي. ربنا يوسع رزقك يا معلم. # speaker:nadia # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.meet_nadia
-> END

=== dina_article_open ===
بجهّز مقال صغير عن ليالي الكورنيش وأكشاك القاهرة القديمة. نفسي يكون معاه رسمة حقيقية بالإيد بدل الصور المكررة، بس لسه بدور على حد بيرسم النيل بإحساس. # speaker:dina # duration:9 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_article_open
-> END

=== nour_sketches_open ===
جمّعت شوية اسكتشات للفلوكة وأنوار الكوبري والكشك وقت الغروب. نفسي في يوم أشوف رسوماتي جنب كلام يحكي عن المكان ده، مش محبوسة جوه الكراسة بس. # speaker:nour # duration:9 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.nour_sketches_open
-> END

=== dina_nour_ask ===
سمعت إن فيه بنت بتقعد هنا العصر ترسم النيل.. اسمها نور، صح؟ لو شفتها قبلي، ممكن تسألها لو تحب تشارك برسمة في مقالي عن الكورنيش؟ # speaker:dina # duration:9 # loc:story.corniche_web.dina_nour_ask
* [أكيد، أول ما أشوف نور هوصلها كلامك. # policy_choice:promise # loc:story.corniche_web.dina_nour_ask_yes]
 تسلم بجد! قولها على راحتها خالص ومن غير أي استعجال. # speaker:dina # duration:6 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_nour_ask_confirm
 -> END
* [خليني ما أوعدش، لو جت فرصة هقولها. # policy_choice:postpone # loc:story.corniche_web.dina_nour_ask_later]
 ولا يهمك، لما الظروف تسمح. # speaker:dina # duration:5 # loc:story.corniche_web.dina_nour_ask_okay
 -> END

=== dina_nour_answer ===
في حاجة حابب تحكيلي عنها؟ # speaker:nour # duration:5 # loc:story.corniche_web.dina_nour_answer_prompt
* [دينا بتكتب مقال عن الكورنيش وبتسأل لو تشاركي برسمة من كراستك. # policy_choice:ask # loc:story.corniche_web.dina_nour_answer_ask]
 بجد؟ دي أحلى مفاجأة! قول لدينا إني متحمسة جدًا وعندي اسكتشين للنيل والكوبري هوريهم لها أول ما نتقابل. # speaker:nour # duration:9 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_nour_answer_reply
 -> END
* [نكمّل كلامنا بعدين على مهلك. # policy_choice:postpone # loc:story.corniche_web.dina_nour_answer_later]
 -> END

=== dina_nour_return ===
قابلت نور؟ طمني قالت إيه. # speaker:dina # duration:5 # loc:story.corniche_web.dina_nour_return_prompt
* [نور فرحت جدًا وقالت عندها اسكتشين للنيل هتوريهملك. # policy_choice:deliver # loc:story.corniche_web.dina_nour_return_deliver]
 يا سلام! كده المقال بقى له روح بجد. متشكرة إنك وصلت بيننا يا معلم. # speaker:dina # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_nour_return_reply
 -> END
* [خلينا نحكي فيها بعدين. # policy_choice:postpone # loc:story.corniche_web.dina_nour_return_later]
 -> END

=== salma_evening_open ===
بقالي أسبوع مفيش حصة بتعدي غير وأنا مستنية قعدة آخر النهار هنا. حتى لو قعدت ساكتة، برجع البيت أخف كتير. # speaker:salma # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.salma_evening_open
-> END

=== mona_salma_ask ===
سلمى ما عدّتش النهاردة؟ لو شفتها، اسألها أخبارها إيه وطمنها إني بسأل عليها. # speaker:mona # duration:8 # loc:story.corniche_web.mona_salma_ask
* [حاضر، لو جت هوصلها سلامك. # policy_choice:promise # loc:story.corniche_web.mona_salma_ask_yes]
 تسلم يا معلم، ربنا يطمننا على بعض. # speaker:mona # duration:5 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.mona_salma_ask_confirm
 -> END
* [لو افتكرت هقولها على مهلي. # policy_choice:postpone # loc:story.corniche_web.mona_salma_ask_later]
 ولا يهمك، براحتك. # speaker:mona # duration:5 # loc:story.corniche_web.mona_salma_ask_okay
 -> END

=== mona_salma_answer ===
كنت عايز تقولي حاجة؟ # speaker:salma # duration:4.5 # loc:story.corniche_web.mona_salma_answer_prompt
* [منى كانت بتسأل عليكي وبتطمن. # policy_choice:ask # loc:story.corniche_web.mona_salma_answer_ask]
 يا حبيبتي يا منى.. قولها أنا بخير، بس الشغل كان تقيل شوية، وهنقف عند السور سوا قريب. # speaker:salma # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.mona_salma_answer_reply
 -> END
* [نحكي بعدين على رواقة. # policy_choice:postpone # loc:story.corniche_web.mona_salma_answer_later]
 -> END

=== mona_salma_return ===
شفت سلمى؟ طمني عليها. # speaker:mona # duration:5 # loc:story.corniche_web.mona_salma_return_prompt
* [قالت إنها بخير وبتسلم عليكي وهتقعدوا سوا قريب. # policy_choice:deliver # loc:story.corniche_web.mona_salma_return_deliver]
 الحمد لله، طمنتني. تسلم إنك وصلت السلام. # speaker:mona # duration:6 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.mona_salma_return_reply
 -> END
* [أحكيلك بعدين. # policy_choice:postpone # loc:story.corniche_web.mona_salma_return_later]
 -> END

=== hassan_old_cairo_open ===
زمان في السبعينات، كان على الحتة دي كشك خشب صغير ببراد نحاس وراديو قديم. اللي يعدي يشرب كوباية شاي ويسمع نشرة الأخبار ويمشي رايق. # speaker:hassan # duration:9 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.hassan_old_cairo_open
-> END

=== amgad_old_cairo_open ===
قبل ما الموبايلات تبقى في كل إيد، الجيران كانوا يسيبوا الرسايل عند صاحب الكشك. كان المكان ده زي مكتب بريد صغير للشارع كله. # speaker:amgad # duration:9 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.amgad_old_cairo_open
-> END

=== dina_hassan_ask ===
حكاية أستاذ حسن عن كشك السبعينات عجباني جدًا. لو قابلته، تسأله لو موافق أكتبها في مقالي باسمه أو حتى من غير أسماء؟ # speaker:dina # duration:9 # loc:story.corniche_web.dina_hassan_ask
* [حاضر، هسأله وأرجعلك بالرد. # policy_choice:promise # loc:story.corniche_web.dina_hassan_ask_yes]
 متشكرة قوي، لازم أستأذنه قبل ما أكتب حرف واحد. # speaker:dina # duration:6 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_hassan_ask_confirm
 -> END
* [خلينا نشوف بعدين. # policy_choice:postpone # loc:story.corniche_web.dina_hassan_ask_later]
 مفيش مشكلة خالص. # speaker:dina # duration:5 # loc:story.corniche_web.dina_hassan_ask_okay
 -> END

=== dina_hassan_answer ===
خير يا ابني، في حاجة حابب تسأل فيها؟ # speaker:hassan # duration:5 # loc:story.corniche_web.dina_hassan_answer_prompt
* [دينا بتستأذنك تكتب حكايتك عن كشك زمان في مقالها. # policy_choice:ask # loc:story.corniche_web.dina_hassan_answer_ask]
 دينا الشاطرة دي؟ قولها تكتبها براحتها يا سيدي، بس بلاش ألقاب رسمية.. خليها حكاية بسيطة زي القعدة هنا. # speaker:hassan # duration:9 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_hassan_answer_reply
 -> END
* [نحكي فيها مرة تانية يا أستاذ حسن. # policy_choice:postpone # loc:story.corniche_web.dina_hassan_answer_later]
 -> END

=== dina_hassan_return ===
كلمت أستاذ حسن بخصوص الحكاية؟ # speaker:dina # duration:5 # loc:story.corniche_web.dina_hassan_return_prompt
* [وافق، وقال اكتبيها ببساطة ومن غير ألقاب رسمية. # policy_choice:deliver # loc:story.corniche_web.dina_hassan_return_deliver]
 يا سلام على ذوقه! كده الحكاية بقت أمانة حلوة في المقال. تسلم يا معلم. # speaker:dina # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.dina_hassan_return_reply
 -> END
* [نتكلم فيها بعدين. # policy_choice:postpone # loc:story.corniche_web.dina_hassan_return_later]
 -> END

=== nadia_salma_ask ===
بقولك يا معلم، سلمى لما تعدّي النهاردة، اسألها لو أكلت كويس ولا لسه عايشة ع الشاي والتصحيح. البنت دي بتنسى نفسها. # speaker:nadia # duration:9 # loc:story.corniche_web.nadia_salma_ask
* [من عيني، هسألها وأطمنك يا مدام نادية. # policy_choice:promise # loc:story.corniche_web.nadia_salma_ask_yes]
 ربنا يبارك لك، أهو الواحد يطمن على جيرانه. # speaker:nadia # duration:5 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.nadia_salma_ask_confirm
 -> END
* [لو لقيت وقت مناسب هسألها. # policy_choice:postpone # loc:story.corniche_web.nadia_salma_ask_later]
 براحتك يا ابني. # speaker:nadia # duration:4.5 # loc:story.corniche_web.nadia_salma_ask_okay
 -> END

=== nadia_salma_answer ===
في أخبار من الجيران؟ # speaker:salma # duration:4.5 # loc:story.corniche_web.nadia_salma_answer_prompt
* [مدام نادية بتطمن عليكي وبتسأل لو أكلتي كويس النهاردة. # policy_choice:ask # loc:story.corniche_web.nadia_salma_answer_ask]
 هههه مدام نادية ما بتنساش أبدًا! قولها أكلت وارتحت، وشكرًا على سؤالها الجميل ده. # speaker:salma # duration:8 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.nadia_salma_answer_reply
 -> END
* [خلينا ندردش بعدين. # policy_choice:postpone # loc:story.corniche_web.nadia_salma_answer_later]
 -> END

=== nadia_salma_return ===
ها يا معلم، شفت سلمى؟ # speaker:nadia # duration:4.5 # loc:story.corniche_web.nadia_salma_return_prompt
* [قالتلك أكلت وارتحت وبتشكرك قوي على سؤالك. # policy_choice:deliver # loc:story.corniche_web.nadia_salma_return_deliver]
 الحمد لله، كده الواحد يروّح مطمن. تسلم إيدك يا ابني. # speaker:nadia # duration:6 # policy_action:record # effect:semantic\|record # loc:story.corniche_web.nadia_salma_return_reply
 -> END
* [أقولك بعدين على مهلي. # policy_choice:postpone # loc:story.corniche_web.nadia_salma_return_later]
 -> END
