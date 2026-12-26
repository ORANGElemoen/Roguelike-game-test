# Summit Tally voice script

Every line a character says, with the file name the game looks for. Written by `scripts/tools/write_voice_script.gd` from the game's own text (LoreText), so it always matches what's on screen. Don't edit this file by hand: change the line in `scripts/lore/lore_text.gd` and run the tool again.

## How to record and drop lines in

1. Record each line as its own file: mono, 44.1 or 48 kHz, with about 0.2 s of silence at each end. Do a few takes and keep the best.
2. Make every line about equally loud (normalise them together), so nobody shouts.
3. Save it under the exact name in the File column, inside `godot_project/assets/audio/voice/`. `.ogg` is best; `.wav` and `.mp3` work too.
4. Press F5. The game plays your file in place of the placeholder voice. Lines you haven't recorded keep the placeholder (Settings > Spoken lines: With placeholders), or stay silent (Recorded only).

The words are always on screen as well, so a missing file never breaks anything. Total: 162 lines.

## Jeff (43 lines)

Jeff Morrow, 36, a rates-office clerk on his first mountain. Polite to a fault, nervous, funny; apologises to rocks. Talks to Kevin, his chalk bag.

| File | When | Line |
| --- | --- | --- |
| `jeff/jeff_perfect_01.ogg` | Over Jeff while climbing (perfect) | Oh! Oh, that was nice. Did you see that, Kevin? |
| `jeff/jeff_perfect_02.ogg` | Over Jeff while climbing (perfect) | Feet first. Feet first. Yes! |
| `jeff/jeff_perfect_03.ogg` | Over Jeff while climbing (perfect) | Nana would call that humming. |
| `jeff/jeff_perfect_04.ogg` | Over Jeff while climbing (perfect) | Don't think. Hum. |
| `jeff/jeff_slip_01.ogg` | Over Jeff while climbing (slip) | No, no, I meant to do that. |
| `jeff/jeff_slip_02.ogg` | Over Jeff while climbing (slip) | Sorry! Sorry, rock. |
| `jeff/jeff_slip_03.ogg` | Over Jeff while climbing (slip) | A slip's not a fall. A slip's not a fall. |
| `jeff/jeff_slip_04.ogg` | Over Jeff while climbing (slip) | I did not mean to do that. |
| `jeff/jeff_rest_01.ogg` | Over Jeff while climbing (rest) | Just going to sit here and be a person for a minute. |
| `jeff/jeff_rest_02.ogg` | Over Jeff while climbing (rest) | Kevin, chalk. Thank you, Kevin. |
| `jeff/jeff_rest_03.ogg` | Over Jeff while climbing (rest) | Lovely view. Terrible ledge. |
| `jeff/jeff_safe_01.ogg` | Over Jeff while climbing (safe) | The long way round. The mountain lets me have this one. |
| `jeff/jeff_safe_02.ogg` | Over Jeff while climbing (safe) | Not today, loose rock. |
| `jeff/jeff_top_01.ogg` | Over Jeff while climbing (top) | Up! Right. Next one. |
| `jeff/jeff_top_02.ogg` | Over Jeff while climbing (top) | Got it. Don't look down. Too late. |
| `jeff/jeff_top_03.ogg` | Over Jeff while climbing (top) | Thanks for the holds. |
| `jeff/jeff_summit_01.ogg` | Over Jeff while climbing (summit) | Hello, Nana. |
| `jeff/jeff_missed_01.ogg` | Over Jeff while climbing (missed) | Up. Not pretty. The mountain noticed. |
| `jeff/jeff_missed_02.ogg` | Over Jeff while climbing (missed) | That counts. My knees say it counts. |
| `jeff/jeff_missed_03.ogg` | Over Jeff while climbing (missed) | Made it! Mostly. Ow. |
| `jeff/jeff_fall_01.ogg` | Over Jeff while climbing (fall) | Oh no. Oh no no no. |
| `jeff/jeff_fall_02.ogg` | Over Jeff while climbing (fall) | Kevin! KEVIN! |
| `jeff/jeff_fall_03.ogg` | Over Jeff while climbing (fall) | Not again! |
| `jeff/jeff_crux_act1.ogg` | Before Act 1's major challenge | Right. Look up first. Have a plan before it gets there. |
| `jeff/jeff_crux_act2.ogg` | Before Act 2's major challenge | Answer it as it comes, calmly. Thanks, Grandad. |
| `jeff/jeff_crux_act3.ogg` | Before Act 3's major challenge | The register's up there. Three moves at the top. Don't look down. |
| `jeff/jeff_morning_mags.ogg` | Waking on the inn's doorstep after a fall, after the narration | Morning, Mags. |
| `jeff/jeff_reads_page_0.ogg` | Summit: Jeff reads the opening line of June's page before her voice takes over | 1966. J. Morrow. Not bad. Next time, harder. |
| `jeff/jeff_reads_page_8.ogg` | Summit: Jeff reads the opening line of June's page before her voice takes over | 1990. Jeffrey. |
| `jeff/jeff_reply_8.ogg` | Juniper House, after Jeff reads her grade 8 page | Mostly 'here to fetch her'. |
| `jeff/jeff_fall_act2_01.ogg` | End screen after a fall in Act 2 | Seracs. |
| `jeff/jeff_event_gerald_revenge.ogg` | At the event: Gerald's Revenge | That's my biscuit. That's my other biscuit. Gerald, that's Kevin! |
| `jeff/jeff_event_letter_in_tin.ogg` | At the event: A Letter in a Tin | That's Grandad's writing. |
| `jeff/jeff_event_mags_old_route.ogg` | At the event: Mags's Old Route | 'Left foot. No, the other left.' Thanks, Mags. |
| `jeff/jeff_morning_page_0.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 0 page | She remembered the sandwich. Cheese and pickle. |
| `jeff/jeff_morning_page_1.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 1 page | She told me not to think. Just hum. |
| `jeff/jeff_morning_page_2.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 2 page | Twenty minutes on Grandad's stew. The nurses came in to see. |
| `jeff/jeff_morning_page_3.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 3 page | I rang Mum. She's going to ring Nana on Sunday. |
| `jeff/jeff_morning_page_4.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 4 page | She tapped the watch and said a slip's not a fall. |
| `jeff/jeff_morning_page_5.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 5 page | She said she's glad it's back. |
| `jeff/jeff_morning_page_6.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 6 page | She asked if I'd been leaving tins. I have now. |
| `jeff/jeff_morning_page_7.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 7 page | The baby in the page was me, Mags. |
| `jeff/jeff_morning_page_8.ogg` | Morning at the inn: Jeff answers Mags after reading the grade 8 page | She told me all of it. Then she said to go and write my own. |

## June (17 lines)

Nana June Morrow. Her pages are her own words as she wrote them, from 1966 (young, cocky) to 1990 (older, steady, saying goodbye). Her replies are June at 92: sharp, funny, warm.

| File | When | Line |
| --- | --- | --- |
| `june/june_page_0_1966.ogg` | Her register page for grade 0, 1966 | 1966. J. Morrow. Not bad. Next time, harder. I've been sat up here an hour and I don't want to go down. Arty will say I'm showing off. I say I'm just getting started. A raven came and sat on the box while I ate my sandwich, cheese and pickle, and we shared it, and he didn't say thank you. The sun's coming up over the whole range. Arty's at the bottom with the kettle on. Here's what the summit looks like at sunrise, in case whoever reads this ever wondered. |
| `june/june_page_1_1968.ogg` | Her register page for grade 1, 1968 | 1968. The mountain expects more of me now. Every pitch wants a bigger tally. I've learned to keep the hum going from one move to the next, like carrying a full cup of tea up the stairs without looking at it. Don't think. Hum. |
| `june/june_page_2_1971.ogg` | Her register page for grade 2, 1971 | 1971. Started in the cold with my hands half shut. Arty knitted me gloves so bad they stick to everything. I wore them to the top. We're getting married in the spring, at the hut under the Icefall. He's doing the stew. God help us all. |
| `june/june_page_3_1974.ogg` | Her register page for grade 3, 1974 | 1974. Lily's a year old. Short walks between the pitches this time, hardly a rest, because the walk always feels shorter when somebody's waiting at home. I climbed this one for her, though she won't know it for years. |
| `june/june_page_4_1977.ogg` | Her register page for grade 4, 1977 | 1977. Missed what the mountain wanted on the top pitch and slid twenty metres. Stopped on a ledge with my fingers raw. Climbed back up and finished it. A slip's not a fall. A fall is the mountain's opinion. A slip is just yours, and you can change your mind. |
| `june/june_page_5_1984.ogg` | Her register page for grade 5, 1984 | 1984. Arty died this winter. The camps were cold, and there was nobody at the bottom keeping the kettle on. I climbed anyway, because it was the only thing that felt like him. |
| `june/june_page_6_1987.ogg` | Her register page for grade 6, 1987 | 1987. The mountain's giving me less now: thin caches, empty tins in the scree. So I've started leaving my own, with a sprig of juniper on the lid, and fixing ropes on the worst pitches. The mountain gives you less, so give more. |
| `june/june_page_7_1989.ogg` | Her register page for grade 7, 1989 | 1989. Lily's expecting. I've climbed through every storm the old thing could throw at me this year, hail like gravel and wind like a slammed door. I'd like to finish this before the baby's big enough to ask me to take him up. |
| `june/june_page_8_1990.ogg` | Her register page for grade 8, 1990 | 1990. Jeffrey. You're reading this, so I've forgotten. My mum forgot everything in the end, and I always knew I would too. So I made a deal with the old thing. It keeps everything that's ever been climbed on it: that's what the tally is. I asked it to keep mine, and when they started to go, to bring them up here and hold them till you came to fetch them. It agreed, on its usual terms. Harder every time. It's a fair old mountain. It isn't kind. I didn't climb for the summit, love. I climbed because every time I came down, somebody was waiting with the kettle on. First Arty. Then your mum. Now you. You're four days old with a face like a cross potato, and you're the reason I don't need to come up here any more. So take me down. Put the kettle on. And then, if you want, come back up and write your own. Not bad, Jeffrey. Not bad at all. |
| `june/june_reply_0.ogg` | Juniper House, after Jeff reads her grade 0 page | Cheese and pickle. That's Old Tally, isn't it. I climbed that. Not bad. Next time, harder. |
| `june/june_reply_1.ogg` | Juniper House, after Jeff reads her grade 1 page | Don't think, Jeffrey. Hum. |
| `june/june_reply_4.ogg` | Juniper House, after Jeff reads her grade 4 page | A slip's not a fall. |
| `june/june_reply_5.ogg` | Juniper House, after Jeff reads her grade 5 page | I didn't want that one back. I'm glad it's back. |
| `june/june_reply_6.ogg` | Juniper House, after Jeff reads her grade 6 page | Have you been leaving them? The tins. |
| `june/june_reply_7.ogg` | Juniper House, after Jeff reads her grade 7 page | The baby was you. Did you work that out? |
| `june/june_reply_8.ogg` | Juniper House, after Jeff reads her grade 8 page | Did you sign it? What did you write? |
| `june/june_reply_8_end.ogg` | Juniper House, after Jeff reads her grade 8 page | Go back and write a proper page. |

## Lily (1 lines)

Lily Morrow, Jeff's mum, in her fifties; grew up in Tallyford, now runs a dive shop in Perth. Quiet and moved, on the phone.

| File | When | Line |
| --- | --- | --- |
| `lily/lily_reply_3.ogg` | Juniper House, after Jeff reads her grade 3 page | She never told me she climbed it with me in mind. |

## Mags (57 lines)

Mags, landlady of the Sent-Down Inn. Dry, warm, unflappable; tea solves everything. Sent down 212 times herself.

| File | When | Line |
| --- | --- | --- |
| `mags/mags_fall_act1_01.ogg` | End screen after a fall in Act 1 | Morning. Everyone's first time on the Buttress goes like that. Tea's on. |
| `mags/mags_fall_act1_02.ogg` | End screen after a fall in Act 1 | Loose rock? Have an answer for it before it gets there, love. |
| `mags/mags_fall_act1_03.ogg` | End screen after a fall in Act 1 | Don't name anything up there. You'll get attached. |
| `mags/mags_fall_act2_01.ogg` | End screen after a fall in Act 2 | Seracs? |
| `mags/mags_fall_act2_02.ogg` | End screen after a fall in Act 2 | Answer the Icefall as it comes, calmly. Arthur's words, not mine. |
| `mags/mags_fall_act2_03.ogg` | End screen after a fall in Act 2 | The glacier lies. Always has. Drink your tea. |
| `mags/mags_fall_act3_01.ogg` | End screen after a fall in Act 3 | So close you could see the register. Get some sleep. |
| `mags/mags_fall_act3_02.ogg` | End screen after a fall in Act 3 | The ridge throws everyone off once. June too, if you can believe it. |
| `mags/mags_fall_act3_03.ogg` | End screen after a fall in Act 3 | Thin air does that. You'll get there. |
| `mags/mags_tip_hazard.ogg` | Mags's tip: the first hazard on a profile | That's the mountain asking you a question, love. Answer it with a card, take the long way round, or take the knock. Best have your answer before it lands. |
| `mags/mags_tip_slip.ogg` | Mags's tip: the first slip on a profile | A slip's not a fall, love. June's words. It costs you Grip and breaks the hum, that's all. Run out of Grip, though, and it's my doorstep. |
| `mags/mags_tip_trader.ogg` | Mags's tip: the first trader on a profile | That's Prue and Biscuit. She takes Supplies, not money. Whatever's on sale, she'll tell you it's a mistake. Buy it anyway. |
| `mags/mags_tip_major.ogg` | Mags's tip: the first major challenge on a profile | This is one of the big three, love. Each one plays by its own rules, so read them before you start. And breathe. |
| `mags/mags_tip_p_storm.ogg` | Mags's tip (v0.3): the first storm pitch on a profile | Storm coming in, love. Taller pitch, harder hits. Get your Brace up early and don't dawdle. The gear at the top is worth it. |
| `mags/mags_tip_p_serac.ogg` | Mags's tip (v0.3): the first serac warning on a profile | See that red warning? That's a serac, love. You've two turns to get your Brace up. Don't make me come and fetch you. |
| `mags/mags_tip_p_major.ogg` | Mags's tip (v0.3): the first major challenge pitch on a profile | This is one of the big three, love. It hits hard from the first turn. Top it and there's a camp above with a proper fire. |
| `mags/mags_tip_p_fingertips.ogg` | Mags's tip (v0.3): the first time Fingertips catches you on a profile | Fingertips, love. That's your one catch for the climb. Next time it's my doorstep and a cup of tea. |
| `mags/mags_morning_first.ogg` | Morning at the inn: the first run on a profile | Your name's on the board now, love. Let's see how long it stays short. |
| `mags/mags_morning_grade_1.ogg` | Morning at the inn: the first run at Grade 1 | Grade one. Thin air up there, so every hit lands a bit harder. Don't think. Hum. |
| `mags/mags_morning_grade_2.ogg` | Morning at the inn: the first run at Grade 2 | Grade two. Cold hands. June wore Arthur's awful gloves for this one. |
| `mags/mags_morning_grade_3.ogg` | Morning at the inn: the first run at Grade 3 | Grade three. Short rests. June did this one with a baby waiting at home. Sit down when you can, love. |
| `mags/mags_morning_grade_4.ogg` | Morning at the inn: the first run at Grade 4 | Grade four. Steeper pitches, every one a bit taller. A slip's not a fall, mind. |
| `mags/mags_morning_grade_5.ogg` | Morning at the inn: the first run at Grade 5 | Grade five. The camps are cold up there. Take the good flask. |
| `mags/mags_morning_grade_6.ogg` | Morning at the inn: the first run at Grade 6 | Grade six. The tins run thin. Leave something for whoever's next. |
| `mags/mags_morning_grade_7.ogg` | Morning at the inn: the first run at Grade 7 | Grade seven. Storm season. She climbed through every one of them, for you. |
| `mags/mags_morning_grade_8.ogg` | Morning at the inn: the first run at Grade 8 | Grade eight. Loose rock. Every hit bites a bit harder. Nobody but June has ever finished this one. Yet. |
| `mags/mags_morning_how_was_she.ogg` | Morning at the inn: after a summit that brought a new page | How was she? |
| `mags/mags_morning_run_10.ogg` | Morning at the inn: run 10 | Ten lines on the board. June had ten by her second summer. |
| `mags/mags_morning_run_25.ogg` | Morning at the inn: run 25 | Twenty-five. You're taking up half my board, love. |
| `mags/mags_morning_run_50.ogg` | Morning at the inn: run 50 | Fifty. I'm going to need a bigger ladder. |
| `mags/mags_morning_run_100.ogg` | Morning at the inn: run 100 | A hundred mornings. June would have liked you on that board. |
| `mags/mags_morning_cushion.ogg` | Morning at the inn: after the tenth fall | I've put a cushion out on the doorstep. Don't make me regret it. |
| `mags/mags_morning_kit_alpinist.ogg` | Morning at the inn: the first run with the alpinist kit | That's Dez's old rack. They'll want it back, eventually. |
| `mags/mags_morning_kit_traders_purse.ogg` | Morning at the inn: the first run with the traders_purse kit | Prue's put you on credit. Never seen her do that for anyone. |
| `mags/mags_morning_kit_big_wall.ogg` | Morning at the inn: the first run with the big_wall kit | The Apex lot's kit. Don't let them film you in it. |
| `mags/mags_morning_fall_act1_01.ogg` | Morning at the inn: after a fall in Act 1 | Buttress again? Answer the rock before it lands. |
| `mags/mags_morning_fall_act1_02.ogg` | Morning at the inn: after a fall in Act 1 | That bruise is coming along nicely. Off you go. |
| `mags/mags_morning_fall_act1_03.ogg` | Morning at the inn: after a fall in Act 1 | Kevin's been dusted off. Try the Buttress again. |
| `mags/mags_morning_fall_act2_01.ogg` | Morning at the inn: after a fall in Act 2 | Mind the snow bridges. They lied, and you believed them. |
| `mags/mags_morning_fall_act2_02.ogg` | Morning at the inn: after a fall in Act 2 | The Icefall's still there. Calm, love. Point by point. |
| `mags/mags_morning_fall_act2_03.ogg` | Morning at the inn: after a fall in Act 2 | Hennie says the stew's on, if you get that far. |
| `mags/mags_morning_fall_act3_01.ogg` | Morning at the inn: after a fall in Act 3 | So close. The ridge will still be there today. |
| `mags/mags_morning_fall_act3_02.ogg` | Morning at the inn: after a fall in Act 3 | Thin air yesterday. Breathe slower today. |
| `mags/mags_morning_fall_act3_03.ogg` | Morning at the inn: after a fall in Act 3 | June came off that ridge once too. Up you get. |
| `mags/mags_morning_no_page_01.ogg` | Morning at the inn: after a summit with no new page | Same page as last time? The mountain wants harder. |
| `mags/mags_morning_no_page_02.ogg` | Morning at the inn: after a summit with no new page | Signed the book and no new page. Go a grade up, love. |
| `mags/mags_morning_no_page_03.ogg` | Morning at the inn: after a summit with no new page | Top of the mountain, and still no new page. Harder, she'd say. |
| `mags/mags_morning_any_01.ogg` | Morning at the inn: any other morning | Tea first. Then the mountain. |
| `mags/mags_morning_any_02.ogg` | Morning at the inn: any other morning | Got Kevin? Good. Off you go. |
| `mags/mags_morning_any_03.ogg` | Morning at the inn: any other morning | The mountain's moved again. It always does. |
| `mags/mags_morning_any_04.ogg` | Morning at the inn: any other morning | Mind the marmot. He's been at the bins. |
| `mags/mags_morning_any_05.ogg` | Morning at the inn: any other morning | Fresh line on the board. Go and earn a number for it. |
| `mags/mags_morning_any_06.ogg` | Morning at the inn: any other morning | Back before dark, or back on my doorstep. Tea either way. |
| `mags/mags_morning_any_07.ogg` | Morning at the inn: any other morning | The board's watching, love. So's the mountain. |
| `mags/mags_morning_any_08.ogg` | Morning at the inn: any other morning | Watch wound? Good. She'd want it ticking. |
| `mags/mags_morning_any_09.ogg` | Morning at the inn: any other morning | Prue's on the glacier this week. Take some beans to trade. |
| `mags/mags_morning_any_10.ogg` | Morning at the inn: any other morning | Pack's lighter than you think. So's the mountain, some days. |

## Prue (24 lines)

Prue Aldana, travelling trader with Biscuit the mule. Brisk, cheerful haggler. The sale is always "a mistake".

| File | When | Line |
| --- | --- | --- |
| `prue/prue_greet_01.ogg` | At her stall (greet) | Money's no use on a ledge, but a tin of beans is. |
| `prue/prue_greet_02.ogg` | At her stall (greet) | June's boy! Grandson? Grandson. My mum sold her first crampons. Have a look. |
| `prue/prue_greet_03.ogg` | At her stall (greet) | Biscuit carried all this up from the inn. Make it worth his while. |
| `prue/prue_greet_04.ogg` | At her stall (greet) | Everything's priced fair. Except the sale. The sale's a mistake. |
| `prue/prue_greet_05.ogg` | At her stall (greet) | You look like a man who's lost a glove. I've no gloves. I've got cards. |
| `prue/prue_greet_06.ogg` | At her stall (greet) | Mind Biscuit's feet and he'll mind yours. |
| `prue/prue_sale_01.ogg` | At her stall (sale) | That price is a mistake. Don't tell Biscuit. |
| `prue/prue_sale_02.ogg` | At her stall (sale) | Half that and I'll regret it all the way down. |
| `prue/prue_sale_03.ogg` | At her stall (sale) | Take it before I come to my senses. |
| `prue/prue_buy_01.ogg` | At her stall (buy) | Good choice. June would have haggled, mind. |
| `prue/prue_buy_02.ogg` | At her stall (buy) | Pleasure. Biscuit says thank you. He doesn't, but he would. |
| `prue/prue_buy_03.ogg` | At her stall (buy) | Sold. Keep it dry. |
| `prue/prue_buy_04.ogg` | At her stall (buy) | That'll see you up the next pitch. |
| `prue/prue_meal_01.ogg` | At her stall (meal) | Stew's hot, spoon's clean. Mostly. |
| `prue/prue_meal_02.ogg` | At her stall (meal) | Eat it all. The mountain won't wait, but it'll pause for stew. |
| `prue/prue_sharpen_01.ogg` | At her stall (sharpen) | There. Filed it the way my mum filed June's crampons. |
| `prue/prue_sharpen_02.ogg` | At her stall (sharpen) | Sharper than it was. Don't cut yourself, I don't do plasters. |
| `prue/prue_broke_01.ogg` | At her stall (broke) | Bit short there, love. Come back with more tins. |
| `prue/prue_broke_02.ogg` | At her stall (broke) | Not enough Supplies. I'm a trader, not a charity. Mostly. |
| `prue/prue_broke_03.ogg` | At her stall (broke) | Biscuit says no credit, and I never argue with a mule. |
| `prue/prue_leave_01.ogg` | At her stall (leave) | Mind how you go. And mind the snow bridges. |
| `prue/prue_leave_02.ogg` | At her stall (leave) | Biscuit will miss you. He won't show it. |
| `prue/prue_leave_03.ogg` | At her stall (leave) | Same time next mountain. |
| `prue/prue_event_biscuit_runs_off.ogg` | At the event: Biscuit Runs Off | Biscuit! You absolute pudding! Grab his halter, love, he likes you. |

## Dez (3 lines)

Dez (they/them), a very good climber who keeps getting stranded helping others. Upbeat and kind.

| File | When | Line |
| --- | --- | --- |
| `dez/dez_greet_01.ogg` | Greeting at their event | Oh, it's you! Don't worry, I've only been stuck here an hour. Two, tops. |
| `dez/dez_greet_02.ogg` | Greeting at their event | June's boy! Grandson, sorry. Mind the ledge, it's got opinions. |
| `dez/dez_greet_03.ogg` | Greeting at their event | I came up to help a lad off this ledge. He's fine. I'm not. |

## Hennie (3 lines)

Hennie, keeper of the stone hut under the Icefall. Slow, gruff, kind; quotes Arthur.

| File | When | Line |
| --- | --- | --- |
| `hennie/hennie_greet_01.ogg` | Greeting at their event | Boots off at the door. Arthur's rule, not mine. |
| `hennie/hennie_greet_02.ogg` | Greeting at their event | You'll be June's grandson. Sit. Stew first, questions after. |
| `hennie/hennie_greet_03.ogg` | Greeting at their event | Arthur used to say the mountain's patient. Be more patient. |

## Kasia (4 lines)

Kasia, leader of the sponsored Apex expedition. Confident, camera-ready, competitive but friendly.

| File | When | Line |
| --- | --- | --- |
| `kasia/kasia_greet_01.ogg` | Greeting at their event | Smile, you're on the Apex channel! No? Fine. Want some chalk? |
| `kasia/kasia_greet_02.ogg` | Greeting at their event | The accountant! We've got a bet on you. I said summit. |
| `kasia/kasia_greet_03.ogg` | Greeting at their event | Drone's down, sponsor's furious, and you look like you need a map. |
| `kasia/kasia_event_apex_drone.ogg` | At the event: The Apex Drone Crashes | Is it still recording? Please tell me it's still recording. |

## Narrator (10 lines)

The storyteller between scenes. Warm and unhurried, like reading aloud by a fire. Optional: the game shows the words either way.

| File | When | Line |
| --- | --- | --- |
| `narrator/narr_opening_1.ogg` | The opening, panel 1 | Nana June raised Jeff in the cottage on Juniper Lane, with Old Tally filling the kitchen window. Sixty years ago she was the first person to climb it. This winter, at ninety-two, she looked out of her window and asked what the mountain was called. |
| `narrator/narr_opening_2.ogg` | The opening, panel 2 | A week later a shoebox arrived from her solicitor. Inside was a note in her old handwriting: "Jeffrey. The register's at the top. It's got me in it. Go and fetch me, would you? Mind the marmots. Love, Nana." |
| `narrator/narr_opening_3.ogg` | The opening, panel 3 | Under the note was her Summiteer's Watch: brass, cracked glass, sixty years of weather. When Jeff wound it, it began to tick, and out of the window the mountain seemed to turn, very slightly, towards the sound. |
| `narrator/narr_opening_4.ogg` | The opening, panel 4 | Jeff is thirty-six, works in the rates office and has never climbed anything. At the Sent-Down Inn, Mags looks at his new boots and the price tag on his jacket. "That's June Morrow's watch," she says. "Don't name anything up there. You'll get attached." |
| `narrator/narr_sent_down.ogg` | After a fall, before Jeff's "Morning, Mags." | Old Tally doesn't kill anyone. It sends them down. Jeff wakes on the doorstep of the Sent-Down Inn with an empty pack and a bruise the shape of a handhold. The mountain has moved in the night. |
| `narrator/narr_register_first.ogg` | The first summit, at the register | At the top, a tin box painted red once is chained to an iron stake. Inside is a fat old notebook in plastic. The first page says, in a hand Jeff knows better than his own: "Old Tally. Summit register. Sign in, mind your manners, and put the lid back on." |
| `narrator/narr_register_again.ogg` | Later summits, at the register | The red tin box, the iron stake, the old notebook. Jeff turns to the next blank page and waits. Slowly, a line of faded ink comes up through the paper. |
| `narrator/narr_register_no_page.ogg` | A summit with no new page | Jeff signs the register under Nana's name. No new page comes up today. The next one is a grade harder, the way she climbed it. |
| `narrator/narr_reading.ogg` | Juniper House, before the reading | The next afternoon, at Juniper House, Jeff reads the page to Nana June with the window open and the mountain filling it. |
| `narrator/narr_ending.ogg` | After the last page (Grade 8): Jeff goes to write his own page | The next morning, Jeff walks into the Sent-Down Inn in boots that are no longer new and asks Mags whether the mountain moved in the night. "It always moves," says Mags. On the tally board, beside his name, in the mountain's own chalk, there is a new mark: a little sprig of juniper. Jeff winds the watch, shoulders his pack and goes to write his own page. The end of the beginning. |
