# Website update: versions 1.2 and 1.3

This is the content the Mahjong Atlas site needs for two releases. The site was not updated when
1.2 came out, so both are here.

- **Part 1, version 1.2 (Vietnamese rules): do this now.** 1.2 is released.
- **Part 2, version 1.3 (hand lists): hold until 1.3 is released.** It is in testing. Nothing in
  Part 2 should go live before the owner says 1.3 is on the App Store.

Every piece of copy below is final wording and can be pasted as it is. Every image named below
comes with this brief, in the folder `site/images/` beside it, already sized for the site. The new
images are handed over with the brief and are not in the repository. The alt text given with each
image is part of the content: please use it.

**Revised on 29 December 2026.** If you have an earlier copy of this brief, only Part 2 has changed,
because 1.3 has gained more while in testing:

- The new section (2.2) and the "what's new" block (2.4) have new wording. Use these in place of
  the old ones.
- The note on naming lists in 2.2 is longer.
- Four images have been taken again, under the same file names: `iphone-hand-list.jpg`,
  `iphone-hand-editor.jpg`, `iphone-new-game-lists.jpg` and `ipad-hand-list.jpg`. Two of them have new
  alt text. Please replace the earlier files.

Part 1 is as it was.

The folder `site/` in the repository is a reference copy of the site. Its `index.html` already has
the 1.2 wording of Part 1. It does not have Part 2.

## House style, so new copy matches the old

- "Mahjong Atlas", two words, both capitalised.
- British spelling: honour, colour, favourite.
- Rule sets are named as on the site today: Chinese Official, Hong Kong, Taiwanese, Japanese
  Riichi, Sichuan Bloody Battle, Singaporean, Vietnamese, British, Filipino, Indian, Australian,
  American.
- The four promises stay as they are: pay once, no subscription, no adverts, no account. Nothing in
  either release changes them. The app still makes no network connection.
- Plain sentences. No exclamation marks.

---

## Part 1: version 1.2, Vietnamese rules (live now)

### 1.1 The count goes from eleven to twelve

Everywhere the site says eleven rule sets, it now says twelve. On the reference copy that is four
places:

| Where | New wording |
| --- | --- |
| Line under the main heading | The real four-player game, played twelve ways. For iPhone, iPad and Mac. |
| "Why this one", first card, heading | Twelve ways to play |
| "Why this one", first card, text | The rules of twelve different tables, each scored properly, with every hand explained when it is won. |
| Heading of the rule set list | Twelve rule sets |

Please also search the live site for "eleven" and "11" in page titles, meta descriptions and social
card text, which the reference copy may not have.

### 1.2 A new card in the list of rule sets

Add Vietnamese to the list, between Singaporean and British:

> **Vietnamese**
> Sixteen flowers and eight jokers, each standing for one kind of tile. Set them aside to score,
> keep them to play with, or throw them for a hand of their own.

### 1.3 Optional: a short feature on the new rules

If the site has room for a paragraph on what is new, this is it:

> **New in 1.2: Vietnamese mahjong**
> A twelfth way to play. Vietnamese mahjong has sixteen flowers and eight jokers, and each joker
> stands for one kind of tile only. Set a joker aside to score for it, keep it to finish your hand,
> or throw your flowers and jokers to win a hand made of nothing else. It is scored in phán and
> mủn, with the Classic set of 160 tiles or the Modern game with more jokers.
>
> The rules follow Bridget Young's "How to Play Vietnamese Mahjong", and the help says which
> reading the game makes wherever the rules leave a choice.

Notes on that copy:

- "phán" and "mủn" keep their accents.
- The book is credited by title and author, as above. Please do not link to a shop.

### 1.4 Screenshots for 1.2

| File | What it shows | Alt text | Caption |
| --- | --- | --- | --- |
| `iphone-vietnamese.jpg` | Before play in a Vietnamese hand: two jokers set aside beside the player's name, and a joker with a gold star among the tiles. | Vietnamese mahjong on an iPhone before play begins: two jokers set aside as bonus tiles, and the app asking whether to set any more aside or keep them. | Vietnamese: jokers to set aside or keep |
| `iphone-vietnamese-result.jpg` | A Vietnamese hand won by throwing flowers and jokers, a win only these rules have, scored at 1 mủn. | A Vietnamese hand won on an iPhone by discarding flowers and jokers, with the winning tiles and the score of one mủn. | A hand won by throwing flowers and jokers |
| `ipad-vietnamese.jpg` | The same result on an iPad, upright, with the other players' flowers and jokers on the table round it. | The result of a Vietnamese hand on an iPad: the winning tiles, the score in mủn, and the flowers and jokers the other players had set aside. | Vietnamese on an iPad |

Suggested use: add `iphone-vietnamese.jpg` to the row of phone screenshots under "A closer look".
The other two are there if the feature paragraph of 1.3 is used and wants a picture.

Sizes: the iPhone images are 660 × 1435, a pixel taller than the phone screenshots already on the
site (660 × 1434), which makes no visible difference. The iPad image is upright, 1100 × 1583,
unlike the two landscape iPad images on the site today (1600 × 1200), so it needs its own slot or
a crop. The iPad image shows the simulator's own clock in its status bar (10:46 PM), not the tidy
9:41 of the phone images; crop the top 40 pixels if that matters.

---

## Part 2: version 1.3, hand lists (hold until released)

### 2.1 What the release is, in one paragraph

Clubs play from their own lists of special hands, and no single built-in list suits them all.
Version 1.3 lets a player add hands to any of the twelve games: from a list that comes with the
app, from a list someone sends them, or from a list they make themselves. A hand is built by
pressing pictures of tiles, and a whole list can be passed on as a piece of text. Any hand of a
player's own list can be switched off and on again, and a table that is tired of cheap hands can set
what a hand must be worth to go out.

The app calls these **hand lists**. Please use that term, not "hand sets", "cards" or "packs".
"Card" and "sheet" stay as the names of the American and Australian games' own lists.

### 2.2 A new section for the home page

Suggested place: after the list of rule sets, before "Made for the device in your hand".

> ## Play your club's hands
>
> Every club has its own list of special hands. Mahjong Atlas lets you add yours.
>
> - **Lists that come with the app.** Thompson & Maloney's 84 special hands of the Western game,
>   with their values, ready to add to the Australian and British games. And Australian Scoring
>   Games: 245 hands as Australian clubs and tournaments play them, to play from by itself.
> - **See every hand.** Each hand in a list is shown with an example in tiles, so you can see what
>   it looks like before you play for it.
> - **Make your own.** Build a hand out of parts: a pung, a pair, a chow, a run. Pick the suit and
>   the tiles by pressing them. The app shows the hand as you go, and tells you if it cannot be
>   made.
> - **Start from the game's own.** Copy the Australian sheet or the American card, take hands off,
>   add your own, and play from your version.
> - **Leave a hand out for now.** Switch off any hand in a list of your own. It stays in the list,
>   ready to be switched on again.
> - **No more cheap wins.** In the Australian, British and American games, set what a hand must be
>   worth to go out. The computer players keep to it too.
> - **Pass a list on.** A list is also a piece of text. Copy it, send it to your club, and anyone
>   with the app pastes it in. Nothing is sent by the app itself.
> - **Scored your way.** In the Australian game, choose whether every hand is worth the same or
>   each has its own value, with more choices for how a club plays.

Notes on that copy:

- "Thompson & Maloney" is written with an ampersand, as in the app.
- Do not describe the lists as official, licensed or endorsed. They are the app's own writing of
  each hand.
- "Australian Scoring Games" is the name of a list in the app. Please do not add the name of a
  club, a tournament or a person to it.
- The app comes with a third list, a club's house rules. It is left out of this copy on purpose:
  see 2.5 and 2.6.
- "Nothing is sent by the app itself" matters: it keeps the no-network promise true. Please keep
  the sentence.

### 2.3 Changes to existing copy

| Where | Now | Change to |
| --- | --- | --- |
| Rule set list, Australian | Western style, played from a sheet: the Basic Hand or one of 47 special hands. Points for Mahjong and for fishing, and each hand only once. | Western style, played from a sheet: the Basic Hand or one of 47 special hands, with more to add from a hand list or one of your own. Points for Mahjong and for fishing, and each hand only once. |
| Rule set list, American | The Charleston, jokers, and a card of hands to play for. The card is the app's own. | The Charleston, jokers, and a card of hands to play for. The card is the app's own, and you can copy it and change it. |
| "Opponents at your level" | Three levels of computer player, from a beginner who makes mistakes to an expert who watches what you throw. | No change to the wording. (In 1.3 the two lower levels are easier under Vietnamese rules, where hands are quick.) |

### 2.4 Optional: a "what's new" block for 1.3

> **New in 1.3: hand lists**
> Add hands to any game. A hand list is a list of special hands with their tiles and what each is
> worth, and New Game can add one or several to the rules you are playing.
>
> - Comes with the Thompson & Maloney list: 84 special hands of the Western game.
> - And with Australian Scoring Games: 245 hands as Australian clubs and tournaments play them.
> - Every hand is shown with an example in tiles.
> - Build your own hands by pressing pictures of tiles, or type them. Duplicate a hand to make the
>   next one from it.
> - Copy the Australian sheet or the American card and change it.
> - Switch any hand of your own list off to play without it, and on again when you want it back.
> - Set what a hand must be worth to go out, in the Australian, British and American games.
> - Pass a list on as text.
> - More scoring choices for Australian clubs.
>
> Also in 1.3: when a hand is won, the winner's tiles are shown in the order of the hand that was
> made; the table says which hand of the match you are on, such as hand 10 of 16; and under
> Vietnamese rules the Beginner and Intermediate computer players give you more room.

### 2.5 Screenshots for 1.3

| File | What it shows | Alt text | Caption |
| --- | --- | --- | --- |
| `iphone-hand-list.jpg` | The Thompson & Maloney list open, 84 hands: what the list is, a button to copy it, then each hand with its name, its worth and an example in tiles. | A hand list open on an iPhone: Thompson and Maloney's special hands, each with its name, what it is worth and an example in tiles. | Every hand shown in tiles |
| `iphone-hand-editor.jpg` | A hand of the player's own: the switch to play it or leave it out, its name, the hand as five parts (three pungs of 1s, the four winds and one more wind), and the parts there are to add. | Building a hand on an iPhone: a switch to play the hand or leave it out, its name, the hand drawn as five parts in tiles, and the parts that can be added underneath. | Build a hand out of parts |
| `iphone-hand-part.jpg` | Choosing the tiles of one part: a pung of 9s, the suits to pick from and the number tiles. | Choosing which tiles a pung may be: a row of suits, then the numbers 1 to 9 as tiles, with the 9 chosen. | Pick the tiles by pressing them |
| `iphone-new-game-lists.jpg` | New Game for the Australian rules, with the Thompson & Maloney list switched on above the sheet's own hands, and the other lists below, off. **It also shows the club list "U3A Social House Rules" by name: do not use this image until the owner confirms that club has agreed.** | New Game on an iPhone: a hand list switched on above the game's own hands, with arrows to change their order, and more lists below to switch on. | Add a list to any game |
| `iphone-hand-result.jpg` | A hand won with Crazy Chows, a hand from the added list: the winner's tiles laid out as four mixed chows and a pair, headed "Hand 1 of 2", worth 500. | A hand won with one of the added special hands, Crazy Chows, its tiles laid out part by part with the score underneath. | The winning hand, part by part |
| `ipad-hand-list.jpg` | The same list on an iPad, upright. | A hand list on an iPad, each special hand shown with an example in tiles. | Hand lists on an iPad |

Suggested use: `iphone-hand-list.jpg`, `iphone-hand-editor.jpg` and `iphone-hand-part.jpg`
together beside the new section, in that order, since they tell the story: look at a list, build a
hand, choose its tiles. The others are spares.

Sizes: iPhone images 660 × 1435; the iPad image upright, 1100 × 1583. Like the iPad image
of Part 1, it shows the simulator's own clock (4:23 PM): crop the top 40 pixels if that matters.

### 2.6 Optional page: lists to copy

The owner has said they may put hand lists on the site for players to copy. If so, a page such as
`hand-lists.html` needs three things.

**An introduction:**

> A hand list is a piece of text. Copy one from this page, open Mahjong Atlas, choose Hand Lists
> and then Paste a List, and it is yours to add to a game or to change.

**Each list in a box whose text can be selected and copied whole**, in a fixed-width font, with a
Copy button if the site has one. The text must not be reflowed, have its quotation marks curled or
have its line breaks removed. A short example of the form, which is also a working list:

```
Mahjong Atlas hand list
Name: Three example hands
About: A short list to show the form.

Hand: Dragon's Tail
Tiles: 1-9 A, pung wind, pair dragon
Tiles: 1-9 A, pung dragon, pair wind
Play: concealed
Score australian: 1000, fishing 400

Hand: Windy Ones
Tiles: pung 1 A, pung 1 B, pung 1 C, E S W N, single wind
Play: pungs
Score australian: 1000, fishing 400, exposed 500, exposed fishing 200

Hand: Knitting
Tiles: 7 knitted pairs A B
Play: concealed
Score australian: 500, fishing 200
Score hongkong: 6
```

**Where the lists come from.** The owner will supply the text of each list to publish, exported
from the app (open a list, Share as Text). Please do not publish any list until the owner has
supplied it for that purpose, and that goes for all the lists that come with the app. In particular the club list named "U3A Social House Rules" is
waiting on that club's agreement.

---

## Checklist

Part 1, now:

- [ ] "Eleven" is "twelve" in the four places listed, and nowhere else says eleven.
- [ ] Vietnamese is in the list of rule sets, between Singaporean and British.
- [ ] `iphone-vietnamese.jpg` is in the phone screenshots, with its alt text and caption.
- [ ] Optional: the "New in 1.2" paragraph.

Part 2, when the owner says 1.3 is released:

- [ ] The "Play your club's hands" section is on the home page.
- [ ] The Australian and American lines in the list of rule sets are updated.
- [ ] The three hand-list screenshots are beside the new section, with alt text and captions, and
      are the ones that came with this revision.
- [ ] Optional: the "New in 1.3" block, and the page of lists to copy.

Not to change in either part: the price and "pay once" wording, the privacy page, the support
page, and the statement that the app makes no network connection.
