# BagMate

## 1.7.0

- **A green arrow on upgrades** in the bank window: gear that would be an upgrade for you has it in the top left corner of its picture, on the Bank and Deposit tabs. It needs SwiftQuest, which judges what's an upgrade.
- With JunkMate 0.59.0, your bags have the same arrow, and the key at the bottom of the bags says what it means. JunkMate's option to mark upgrades turns it off in both.
- **Fixed: "Into your bags: x20." without a name,** when you moved something before the game had loaded its name.

## 1.6.7

- **Fixed: the controller's yellow arrow could float outside the window** when a list was scrolled with the mouse wheel or the scroll bar. The cursor now moves along to the nearest line you can see.

## 1.6.6

- **Easier to find in the game's addon list:** it now sits under one heading with the other addons, Bizzal's Forever Toolkit.

## 1.6.5

- **Fixed: with a controller connected, the chat box could lose the keyboard while you were typing,** and your next keys opened windows instead. The check that frees a stuck controller now waits until you are done typing.

## 1.6.4

- **With a controller, the options say how to see the banker's chat:** untick the line. Before, they said to hold Shift, which a controller can't do.
- **Your controller's own button names everywhere:** PlayStation and Nintendo controllers get their own button names in X's texts.
- The page with errors for a bug report says when something takes a keyboard, and that a screenshot of it helps just as much.

## 1.6.3

- **The key at the bottom of your bags shows JunkMate's pictures** (JunkMate 0.57.0 or newer): a chest for the bank, an envelope to mail to an alt, a gavel for the auction house, a coin for a vendor, a sparkle to disenchant. An item's tooltip shows the same one.
- American spelling throughout.

## 1.6.2

- **A padlock on what you keep.** With JunkMate 0.56.0, items on its Keep page show a padlock in your bags and in the bank window, and the key under your bags says what it means. Without JunkMate, nothing changes.

## 1.6.1

- **Deleted characters go by themselves.** The game is asked who is on your account, so somebody you deleted leaves the lists without AltGlance or anything to remove by hand. What was saved about them is erased.
- New file: needs a full restart of the game (not just /reload).

## 1.6.0

- **Tips for new players, one at a time.** The first time you use the bank window, a short tip along the bottom says what to do on the page you're on, with a gold frame around the button it means. "Got it" (X on a controller) shows the next one, and each tip comes only once. Tips have their own space, so nothing is covered.
- **Tips button** at the top of the window: see a page's tips again, or press it while one shows to stop them. If you already had the addon, tips stay away until you press it.

## 1.5.1

- **The strip along the bottom is always there with a controller.** It says what the cursor is on. It used to go away when the window sat at the side of the screen. X still shows the whole tooltip, beside the window when there's room.

## 1.5.0

- **What a thing is, always in sight.** With a controller and no room beside the window for a tooltip, as on a handheld, the window has a strip along the bottom that says what the cursor is on: an item in the game's own words, or what a button does. Nothing to press and nothing covered. With room beside the window, the tooltip sits there. **X Details** opens an item's whole tooltip, with what your other addons add to it; X again puts it away.
- **Your characters say who they are.** With the cursor on a character on the Your characters tab you see level and class, gold, where and when you last played them, free bag space and professions. Most of it comes from the AltGlance addon.
- **The game's "Equipped" tooltip no longer lies on top of the window** unless you hold Shift or asked for details with X.

## 1.4.0

- **With a controller, the hints at the bottom of the window say what each button does right now,** and change as you move. The pictures match your controller: Cross and Circle on PlayStation, A and B on Xbox, Nintendo's own letters.
- The Y picture on green buttons follows your controller too.
- New file: needs a full restart of the game (not just /reload).

## 1.3.8

- A deleted character you removed in AltGlance, JunkMate or MailMate is gone from BagMate's lists too.

## 1.3.7

- Deposit leaves gear your SecondOpinion plan wants you to wear in your bags. It offered such a sword with the gear to disenchant.

## 1.3.6

- A row's tooltip keeps up with its row: after the list changed, the old item's tooltip stayed over the new one.

## 1.3.5

- Auction house items are marked teal, matching JunkMate 0.50.1: gold looked the same as the quest border.

## 1.3.4

- Chat lines now start with the suite's gold-brown name color, the same as the rest of Bizzal's Forever addons.
- The Options window's ticks and outlines use the suite's gold-brown, like the other addons' Options.
- **B closes the loot window while BagMate's windows are open.** It's borrowed again once looting ends.
- Under the hood: a chat line given a number or nothing no longer causes a Lua error.
- Under the hood: README's "More from this author" list refreshed (handhelds like the Legion Go, current descriptions).
- Under the hood: when something inside the addon goes wrong, the error log keeps every answer the code was giving back (a function returning a gap, like 1, nil, 3, lost the 3).

## 1.3.3

- **Clearer `/bagmate` help and replies:** `/bagmate off` now says it turns off all of BagMate (the game's own bank window and bags, and the banker's chat as usual), and `/bagmate window` says it switches only the bank window. `/bagmate on` and `off` also switch the bags window straight away.
- **Lighter in the background:** the check that the banker's chat is never left invisible no longer runs three times a second all session; it runs only as a chat window opens.

## 1.3.2

- **The controller's B closes the error-copy window** (`/bagmate errors copy`), like Escape and its X. B goes back to its usual job once the window is closed, and at once when a fight starts.

## 1.3.1

- **One "skip the banker's chat" setting:** with JunkMate 0.47.7 or later, BagMate's tick decides for both, so unticking it now really shows the banker's chat. It still works with BagMate's own window off.
- **The "BagMate on" and "own bank window" ticks in Options work at once** with the bank open, like `/bagmate on`, `off` and `window`, not only at the next visit.
- The Size button's tooltip now says auto is medium (not large) with a controller.

## 1.3.0

- **What the colored borders mean.** A key at the bottom of the bags shows each border color in your bags right now: the game's (Quest, Junk, Common, Uncommon, Rare, Epic) and JunkMate's tidy borders (Bank, Mail to alt, Auction, Disenchant, Vendor).
- **Item tooltips say it too:** an item with a quest border or a JunkMate border gets a line saying what it means, for example "JunkMate border: put it in the bank: your professions use it". JunkMate's part needs JunkMate 0.47.6.

## 1.2.0

- **Gear for your plan gets its own group.** With SecondOpinion 0.10.0 or later, gear in your bags that meets a gear goal of your SecondOpinion plan (the right slot and item level, better for your talent path, wearable now) is grouped first in the bags, under "For your plan", so an upgrade you looted or got from a quest is easy to spot. Its tooltip says why.

## 1.1.0

- **Recipes tab.** With AuctionMate installed, the recipes you looked at lately (and the ones you asked for at the crafting window) whose reagents are in your bank, right in the bank window. Choose one to see what it takes and what the bank has, then press **Take for one craft** (Y on a controller, or press the recipe again). AuctionMate's separate list beside the bank stays away while this window is up, so the controller stays here.
- The first time after updating, quit the game and start it again (a new file was added).

## 1.0.12

- **What your quests ask for goes in the Quest group:** Goretusk Liver, Golem Isospring and such, even though the game calls them crafting reagents, in the bags and in the bank list (now first). Kept there until the quest is handed in.
- **A quest goal marked (Complete) is still read.**

## 1.0.11

- **The controller cursor does less in the background:** it only looks the window over while a controller is in use, and once a second (not four times) while it stays on one button.
- **The controller recorder only notes things while a controller is in use.**

## 1.0.10

- **Lighter while your bags are open:** the check that keeps the bag slots grouped (it runs every frame, so they never show ungrouped) no longer leaves anything behind for the game to clean up, which matters most on a handheld.
- Errors from other addons cost less: BagMate only looks closer when an error could be its own, and not again for the same error repeating.

## 1.0.9

- **No controller notes in chat, ever.** The test switch (/padlog) is gone, so the controller lines can't fill your chat any more, even if you had turned them on while testing. The record is still kept quietly in the saved data. Chat only speaks up if the controller really is stuck, to say how to free it.

## 1.0.8

- **No controller notes in chat.** The controller record is still kept quietly in the saved data, so a stuck controller can be tracked down. Type **/padlog on** to see the notes in chat as well, and **/padlog off** to hide them again.

## 1.0.7

- **Controller record, for testing:** while you test, the chat shows what the controller is doing: each button layer the game turns on or off and which code asked for it, the ring menu opening and closing, and this window taking the controller and letting it go. Every line is also kept in the saved data, and anything left stuck is saved with the lines before it. Type **/padlog off** to stop the chat lines (they are still kept) and **/padlog on** to see them again. TalentMate, MailMate, AuctionMate and BagMate all keep the record, and only one of them writes to chat.

## 1.0.6

- **Controller record:** notes every button layer the game turns on or off and which code asked for it, and whether the game's ring menu is open, so the next time the controller gets stuck the record names the cause. The open ring menu is no longer mistaken for a stuck controller.

## 1.0.5

- **Closed in a fight:** the game is told the window has gone as soon as the fight is over, which frees the controller's buttons and the X prompt (before, the screen had to be tapped).
- **The game's yellow pointer** is put away if it stays on screen after the window closes.
- Y passes over a grayed-out green button.

## 1.0.4

- The game's yellow pointer left on screen after a window closed (holding the stick and D-pad until the screen was tapped) is put away.

## 1.0.3

- The controller record no longer says "stuck" for the game's pointer when it is hidden (it was set off right after a reload, with nothing wrong).

## 1.0.2

- The controller record also looks at the game's button layers (what hides the X prompt and takes the buttons), and lets go of a window the game still holds after it has closed, which frees the controller.

## 1.0.1

- A record for a rare controller fault: now and then, after talking to someone, the controller stayed in pointer mode until the screen was tapped. If it looks stuck with nothing open, BagMate says so in chat and keeps a note of what the game still thought was open, so it can be fixed.

## 1.0.0

- The first release: a clean bank window (Bank, Deposit, Tidy up, Bank slots and Your characters) and one clean bag window grouped by kind, for keyboard, controller and touch.
- **Y presses the green button** (Put in the bank, Tidy now) from anywhere in the window.
- **The D-pad goes where you look:** Up and Down keep to the same column, Left and Right to the same row, back the way you came returns you, and lists scroll row by row. In the bags too, where the game counted slots and the grouping mixed them up.
