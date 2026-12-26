INCLUDE context.inkinc
{mode == 1: -> arrival}
{mode == 2: -> served}
{mode == 3: -> waiting}
{mode == 4: -> ambient}
{topic_id == "hospitality_memory": -> hospitality_memory}
{topic_id == "memory": -> memory}
-> smalltalk
=== arrival ===
{character_id:
- "nadia":
 {line_variant:
 - 0: مساء الخير، سندوتش كبدة آخده معايا وأنا مروّحة لو سمحت. # speaker:nadia # duration:5 # loc:story.visitors.line_001
 - 1: إزيك يا معلم؟ واحد كبدة للسكة، مش هعطلك. # speaker:nadia # duration:5 # loc:story.visitors.line_002
 - else: لسه طالعة من عند أختي.. قلت آخد العشا من عندك. # speaker:nadia # duration:5 # loc:story.visitors.line_003
 }
- "farid":
 {line_variant:
 - 0: قفلت الورشة خلاص.. سندوتش كبدة وأنا واقف هنا أريح ضهري. # speaker:farid # duration:6 # loc:story.visitors.line_004
 - 1: واحد كبدة يا ريس، إيدي واجعاني من الشغل ومش قادر أطبخ. # speaker:farid # duration:6 # loc:story.visitors.line_005
 - else: مساء الخير. اعملنا سندوتش عشان نعرف نكمّل السكة. # speaker:farid # duration:5 # loc:story.visitors.line_006
 }
- "salma":
 {visit_count > 1:
  {line_variant:
  - 0: مساء الخير تاني. قلت أشرب الشاي هنا بدل زحمة البيت. # speaker:salma # duration:5 # loc:story.visitors.line_007
  - 1: مساء النور. النهاردة عايزة كوباية شاي من غير كراسات ولا تصحيح. # speaker:salma # duration:6 # loc:story.visitors.line_008
  - else: أهلًا يا معلم، لقيت الكرسي فاضي قلت دي علامة.. شاي لو سمحت. # speaker:salma # duration:6 # loc:story.visitors.line_009
  }
 - else:
  أنا سلمى، بادرّس في المدرسة اللي ورا. كوباية شاي وأقعد شوية لو سمحت. # speaker:salma # duration:6 # loc:story.visitors.line_010
 }
- "youssef":
 {line_variant:
 - 0: كوباية شاي يا معلم.. هراجع ورقتين قبل ما أروّح. # speaker:youssef # duration:5 # loc:story.visitors.line_011
 - 1: مساء الخير. شاي وأنا أستنى صاحبي، لو افتكر ييجي! # speaker:youssef # duration:5 # loc:story.visitors.line_012
 - else: خلصنا المحاضرات بالعافية.. شاي على رواقة بقى. # speaker:youssef # duration:5 # loc:story.visitors.line_013
 }
- "dina":
 {visit_count > 1:
  {line_variant:
  - 0: مساء الخير يا معلم، واحد كبدة قبل ما أكمّل مسودة المقال. # speaker:dina # duration:5 # loc:story.visitors.dina_arr_0
  - 1: لسه نازلة من مكتب الجريدة.. كوباية شاي ولا سندوتش كبدة يفوّقوني. # speaker:dina # duration:6 # loc:story.visitors.dina_arr_1
  - else: الليل هنا أهدى من أي مكتب.. واحد كبدة على ذوقك. # speaker:dina # duration:5 # loc:story.visitors.dina_arr_2
  }
 - else:
  أنا دينا، بدرس إعلام وبكتب حاجات صغيرة عن القاهرة. واحد كبدة لو سمحت. # speaker:dina # duration:6 # loc:story.visitors.dina_arr_intro
 }
- "nour":
 {visit_count > 1:
  {line_variant:
  - 0: مساء النور، كوباية شاي دافية قبل ما الشمس تغيب ع الميه. # speaker:nour # duration:5 # loc:story.visitors.nour_arr_0
  - 1: لقيت الكرسي فاضي والهوا حلو.. شاي لو سمحت وأقعد أرسم شوية. # speaker:nour # duration:6 # loc:story.visitors.nour_arr_1
  - else: خلّصت استوديو الكلية وجيت أشم هوا.. بطاطس في الفرن أو شاي. # speaker:nour # duration:6 # loc:story.visitors.nour_arr_2
  }
 - else:
  أهلًا، أنا نور.. بدرس عمارة وبحب أرسم النيل من هنا. كوباية شاي لو سمحت. # speaker:nour # duration:6 # loc:story.visitors.nour_arr_intro
 }
- else: -> END
}
-> END
=== served ===
{line_variant:
- 0: تسلم يا معلم، آخد طلبي على رواقة. # speaker:{character_id} # duration:5 # loc:story.visitors.received_0
- 1: متشكر على تعبك. # speaker:{character_id} # duration:5 # loc:story.visitors.received_1
- else: الله يبارك لك، تسلم. # speaker:{character_id} # duration:5 # loc:story.visitors.received_2
}
-> END
=== waiting ===
{line_variant:
- 0: على مهلك.. بس افتكر طلبي لما تفضى. # speaker:{character_id} # duration:4.5 # loc:story.visitors.line_035
- 1: لسه فاكرني يا معلم؟ أنا واقف هنا. # speaker:{character_id} # duration:4.5 # loc:story.visitors.line_036
- else: لو الخامات خلصت قولّي، مفيش مشكلة. # speaker:{character_id} # duration:4.5 # loc:story.visitors.line_037
}
-> END
=== memory ===
{previous_food == "tea":
 {previous_quality >= 2:
  الشاي بتاع آخر مرة كان مظبوط. عشان كده قلت أعدّي تاني. # speaker:{character_id} # duration:6 # loc:story.visitors.line_038
 - else:
  الشاي آخر مرة ما كانش على مزاجي قوي.. نجرب تاني النهاردة. # speaker:{character_id} # duration:6 # loc:story.visitors.line_039
 }
- else:
 {previous_quality >= 2:
  السندوتش بتاع المرة اللي فاتت كان حلو.. افتكرته وأنا معدّي. # speaker:{character_id} # duration:6 # loc:story.visitors.line_040
 - else:
  آخر سندوتش كان محتاج يتظبط شوية، بس كلنا عندنا أيام متعبة. # speaker:{character_id} # duration:6 # loc:story.visitors.line_041
 }
}
-> END
=== ambient ===
{character_id:
- "mona":
 {line_variant:
 - 0: شايفين الفلوكة الصغيرة دي؟ لسه كانت عند الكوبري من شوية. # speaker:mona # duration:6 # loc:story.visitors.line_042
 - 1: الهوا هنا أحسن من بلكونة البيت النهاردة. # speaker:mona # duration:5 # loc:story.visitors.line_043
 - else: خلاص هاقف دقيقتين كمان وبعدين أروّح. # speaker:mona # duration:5 # loc:story.visitors.line_044
 }
- "hassan":
 {line_variant:
 - 0: النيل بالليل ليه هيبة تانية. # speaker:hassan # duration:5 # loc:story.visitors.line_045
 - 1: المراكب شغالة لسه.. ربنا يرزق الناس كلها. # speaker:hassan # duration:5 # loc:story.visitors.line_046
 - else: النسمة اتغيّرت.. باين الليل هيبقى ألطف. # speaker:hassan # duration:5 # loc:story.visitors.line_047
 }
- "youssef":
 {line_variant:
 - 0: بقالي عشر دقايق في نفس الصفحة.. واضح إن المذاكرة خلصت النهاردة. # speaker:youssef # duration:6 # loc:story.visitors.line_048
 - 1: صاحبي ده لو قال خمس دقايق تبقى نص ساعة. # speaker:youssef # duration:5 # loc:story.visitors.line_049
 - else: يمكن أتمشى شوية بدل ما أفضل باصص في الورق. # speaker:youssef # duration:5 # loc:story.visitors.line_050
 }
- "dina":
 {line_variant:
 - 0: أنوار الكوبري على الميه بالليل تفتح نفس الواحد للكتابة. # speaker:dina # duration:5 # loc:story.visitors.dina_amb_0
 - 1: بكتب كلمتين في النوتة قبل ما أنساهم في الزحمة. # speaker:dina # duration:5 # loc:story.visitors.dina_amb_1
 - else: أحلى حكايات البلد بتطلع لما الدوشة تهدى شوية. # speaker:dina # duration:5 # loc:story.visitors.dina_amb_2
 }
- "nour":
 {line_variant:
 - 0: ظل الفلوكة على الميه دلوقتي خط واحد ناعم.. لازم ألحق أرسمه. # speaker:nour # duration:6 # loc:story.visitors.nour_amb_0
 - 1: إيدي كلها فحم رسم، بس لون الغروب النهاردة يستاهل. # speaker:nour # duration:5 # loc:story.visitors.nour_amb_1
 - else: كل مرة أقف عند السور أشوف تفصيلة جديدة في الكوبري. # speaker:nour # duration:5 # loc:story.visitors.nour_amb_2
 }
- else:
 {line_variant:
 - 0: هوا النيل يرد الروح بعد يوم طويل. # speaker:{character_id} # duration:5 # loc:story.visitors.line_051
 - 1: مساء الخير على الناس الرايقة. # speaker:{character_id} # duration:4 # loc:story.visitors.line_052
 - else: لفة صغيرة ع الكورنيش ونروّح بقى. # speaker:{character_id} # duration:5 # loc:story.visitors.line_053
 }
}
-> END
=== smalltalk ===
{character_id:
- "nadia":
 {line_variant:
 - 0: أنا نادية، ساكنة في الشارع اللي ورا. ساعات باعدّي وأنا راجعة من عند أختي. # speaker:nadia # duration:6 # loc:story.visitors.line_054
 - 1: النهاردة كنت مستعجلة من الصبح.. أخيرًا لقيت عشر دقايق لنفسي. # speaker:nadia # duration:6 # loc:story.visitors.line_055
 - else: ريحة الأكل بتوصل لحد أول الشارع.. ربنا يرزقك. # speaker:nadia # duration:5 # loc:story.visitors.line_056
 }
- "farid":
 {line_variant:
 - 0: أنا فريد، بتاع الورشة. طول اليوم دوشة مواتير.. هنا الواحد يسمع نفسه. # speaker:farid # duration:6 # loc:story.visitors.line_057
 - 1: غيرت سير مروحة عربية النهاردة.. ورجعت البيت لقيت مروحتي واقفة! # speaker:farid # duration:6 # loc:story.visitors.line_058
 - else: يومين وأقفل الورشة بدري، نفسي أشوف الغروب مرة. # speaker:farid # duration:6 # loc:story.visitors.line_059
 }
- "salma":
 {line_variant:
 - 0: آخر حصة النهاردة كانت رسمة عن النيل. كل طفل شايفه بطريقة. # speaker:salma # duration:6 # loc:story.visitors.line_060
 - 1: هصحح الكراسات بعدين.. مش لازم آخد المدرسة معايا كل حتة. # speaker:salma # duration:6 # loc:story.visitors.line_061
 - else: واحد من العيال رسم المركب أكبر من الكوبري.. يمكن عنده حق! # speaker:salma # duration:6 # loc:story.visitors.line_062
 }
- "mona":
 {line_variant:
 - 0: أنا منى، جارتكم من آخر الشارع. مش جاية أطلب، بس أحب أقف عند السور شوية. # speaker:mona # duration:6 # loc:story.visitors.line_063
 - 1: نزلت أجيب عيش ولفّيت اللفة الطويلة عشان أعدّي من هنا. # speaker:mona # duration:6 # loc:story.visitors.line_064
 - else: النهاردة مفيش مشاوير تاني.. أهو وقت صغير لنفسنا. # speaker:mona # duration:5 # loc:story.visitors.line_065
 }
- "youssef":
 {line_variant:
 - 0: أنا يوسف، في الجامعة. هنا الورق ما بيبانش تقيل زي أوضة المذاكرة. # speaker:youssef # duration:6 # loc:story.visitors.line_066
 - 1: الامتحان لسه عليه وقت.. أنا بس بحاول أقنع نفسي بكده. # speaker:youssef # duration:6 # loc:story.visitors.line_067
 - else: لما أخلّص امتحانات هاجي هنا من غير الشنطة دي خالص. # speaker:youssef # duration:6 # loc:story.visitors.line_068
 }
- "hassan":
 {line_variant:
 - 0: الناس بتناديني أستاذ حسن، مع إني بطلت شغل من سنين. الاسم فضل بس. # speaker:hassan # duration:6 # loc:story.visitors.line_069
 - 1: كنت باعدّي من هنا وأنا رايح الشغل زمان.. دلوقتي باجي من غير ميعاد. # speaker:hassan # duration:6 # loc:story.visitors.line_070
 - else: أحب القعدة اللي ما تحتاجش الواحد يتكلم فيها طول الوقت. # speaker:hassan # duration:6 # loc:story.visitors.line_071
 }
- "mahmoud":
 {line_variant:
 - 0: أنا وسمير بنختلف في كل حاجة إلا القعدة هنا. # speaker:mahmoud # duration:5 # loc:story.visitors.line_072
 - 1: ماتسمعش كلام سمير في الكورة.. بس صاحبي من أيام المدرسة. # speaker:mahmoud # duration:6 # loc:story.visitors.line_073
 - else: خلّينا في الشاي أحسن، الكورة تعبت أعصابنا كفاية. # speaker:mahmoud # duration:5 # loc:story.visitors.line_074
 }
- "samir":
 {line_variant:
 - 0: محمود لو فريقه خسر يلوم أي حاجة إلا الفريق. # speaker:samir # duration:5 # loc:story.visitors.line_075
 - 1: أنا جاي للقعدة والأكل.. خناقة الكورة بتيجي لوحدها. # speaker:samir # duration:5 # loc:story.visitors.line_076
 - else: النهاردة هاروّح بدري، عندي مشوار الصبح. # speaker:samir # duration:5 # loc:story.visitors.line_077
 }
- "dina":
 {line_variant:
 - 0: أنا دينا، بكتب تحقيقات قصيرة عن أماكن القاهرة القديمة وناسها. # speaker:dina # duration:6 # loc:story.visitors.dina_talk_0
 - 1: في الكلية بيقولوا الصحفي يجري ورا الخبر الكبير.. بس أنا بحب حكايات الكورنيش الهادية. # speaker:dina # duration:6 # loc:story.visitors.dina_talk_1
 - else: كشكك ده فيه روح قديمة، الواحد يرتاح هنا أكتر من أي كافيه. # speaker:dina # duration:6 # loc:story.visitors.dina_talk_2
 }
- "nour":
 {line_variant:
 - 0: أنا نور، بدرس عمارة وبنزل بالكراسة أرسم البلكونات القديمة والفلوكة. # speaker:nour # duration:6 # loc:story.visitors.nour_talk_0
 - 1: ساعات اللوحة في الكلية بتبقى ناشفة، بس هنا الخطوط بتطلع لوحدها. # speaker:nour # duration:6 # loc:story.visitors.nour_talk_1
 - else: بحب نور الكشك وقت المغرب، بيدي الدنيا دفء غريب على الميه. # speaker:nour # duration:6 # loc:story.visitors.nour_talk_2
 }
- else:
 {hour < 18:
  الشارع لسه زحمة.. هوا النيل أحسن من الوقفة عند الإشارة. # speaker:{character_id} # duration:6 # loc:story.visitors.line_078
 - else:
  لفة ع الكورنيش قبل البيت.. الواحد محتاج يهدى شوية. # speaker:{character_id} # duration:5 # loc:story.visitors.line_079
 }
}
-> END

=== hospitality_memory ===
{previous_settlement == "gift" || hospitality_gift:
 لسه فاكر المرة اللي عزمتني فيها. مش حكاية الأكل، ذوقك هو اللي عالق معايا. # speaker:{character_id} # duration:8 # loc:story.visitors.hospitality_001
- else:
 فاكر يوم ما حكيت لك إني مزنوق؟ فاهم ظروفك والله، وقعدتنا سوا ما اتغيّرتش. # speaker:{character_id} # duration:8 # loc:story.visitors.hospitality_002
}
-> END
